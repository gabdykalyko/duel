class ChallengesController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :create, to: 20, within: 1.hour
  before_action :set_challenge, only: [ :show, :accept, :decline, :cancel, :attend, :no_show, :schedule ]

  def index
    challenges = current_user.challenges
    challenges = challenges.where(status: params[:status]) if params[:status].present?

    challenges = challenges.includes(:challenger, :opponent, :sport, :ladder, league_division: :season).order(created_at: :desc)
    render json: { challenges: challenges.map { |c| ChallengeSerializer.new(c).serializable_hash } }
  end

  def show
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  def create
    opponent = User.find_by(id: challenge_params[:opponent_id])
    if opponent && !Conversation.allowed_between?(current_user, opponent)
      return render json: { error: I18n.t("errors.challenge_blocked", default: "Can't challenge this user") }, status: :forbidden
    end

    challenge = current_user.challenges_sent.build(challenge_params)
    challenge.proposed_at = Time.current
    # On a ladder, two challenges at once must not both find a player free.
    saved = challenge.ladder ? challenge.ladder.with_lock { challenge.save } : challenge.save
    if saved
      ChallengeExpiryJob.set(wait_until: challenge.expires_at).perform_later(challenge.id)
      Notification.create_safely(challenge.opponent, :challenge_received, {
        challenge_id: challenge.id,
        actor_full_name: current_user.full_name || current_user.email,
        sport_name: challenge.sport.name(:en),
        message: challenge.message
      })
      render json: { challenge: ChallengeSerializer.new(challenge).serializable_hash }, status: :created
    else
      render json: { errors: challenge.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def accept
    return render_forbidden unless @challenge.opponent_id == current_user.id
    return render_invalid_state unless @challenge.status_pending?

    # An answer to an open posting: the first one accepted takes the slot, and
    # the others are told it is gone.
    if (game = @challenge.open_game)
      declined = nil
      Challenge.transaction do
        declined = game.fill_with!(@challenge)
        raise ActiveRecord::Rollback if declined.nil?
        @challenge.update!(status: :accepted, accepted_at: Time.current)
      end
      return render_invalid_state if declined.nil?
      OpenGame.tell_closed(declined, current_user)
    else
      @challenge.update!(status: :accepted, accepted_at: Time.current)
    end
    GameReminderJob.schedule_for(@challenge)
    Notification.create_safely(@challenge.challenger, :challenge_accepted, common_payload)
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  def decline
    return render_forbidden unless @challenge.opponent_id == current_user.id
    return render_invalid_state unless @challenge.status_pending?
    @challenge.update!(status: :declined)
    Notification.create_safely(@challenge.challenger, :challenge_declined, common_payload)
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  # A sent challenge can be taken back by whoever sent it. An agreed game can be
  # called off by either player — before, the one who accepted had no way out
  # but not to come. Inside the last day it counts as a late cancellation.
  def cancel
    if @challenge.status_pending?
      return render_forbidden unless @challenge.challenger_id == current_user.id
    elsif @challenge.status_accepted?
      return render_forbidden unless @challenge.participant?(current_user)
    else
      return render_invalid_state
    end

    was_accepted = @challenge.status_accepted?
    @challenge.update!(
      status:         :cancelled,
      cancelled_by:   current_user,
      cancelled_late: @challenge.late_to_cancel?
    )
    if was_accepted && (game = @challenge.open_game)
      # The responder backed out: the slot goes back up. The author called off
      # their own posting's game: it comes down.
      if current_user.id == @challenge.challenger_id
        game.reopen!
      else
        game.update!(status: :withdrawn) if game.status_filled?
      end
    end
    Notification.create_safely(@challenge.opponent_for(current_user), :challenge_cancelled, common_payload)
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  # Setting or moving the time and court of an agreed game — how a league
  # pairing, which starts with neither, gets them, and how any game moves when
  # plans change. Starts the reminders over and asks both to confirm again.
  def schedule
    return render_forbidden unless @challenge.participant?(current_user)
    return render_invalid_state unless @challenge.status_accepted? && @challenge.match.nil?

    at = Time.zone.parse(params.dig(:challenge, :scheduled_for).to_s) rescue nil
    if at.nil? || at <= Time.current
      @challenge.errors.add(:scheduled_for, :must_be_in_the_future)
      return render json: { errors: @challenge.errors.full_messages }, status: :unprocessable_entity
    end

    location = params.dig(:challenge, :location)
    @challenge.assign_attributes(
      scheduled_for: at,
      challenger_confirmed_at: nil, opponent_confirmed_at: nil,
      reminded_day_at: nil, reminded_soon_at: nil
    )
    @challenge.location = location.to_s.strip.presence if params[:challenge]&.key?(:location)
    return render json: { errors: @challenge.errors.full_messages }, status: :unprocessable_entity unless @challenge.save

    GameReminderJob.schedule_for(@challenge)
    Notification.create_safely(@challenge.opponent_for(current_user), :game_scheduled, common_payload.merge(
      scheduled_for: at.iso8601, location: @challenge.location
    ))
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  # "I'll be there." Tells the other player, which is the point of it.
  def attend
    return render_invalid_state unless @challenge.confirmable_by?(current_user)

    @challenge.confirm_attendance!(current_user)
    Notification.create_safely(@challenge.opponent_for(current_user), :game_attending, common_payload.merge(
      scheduled_for: @challenge.scheduled_for.iso8601
    ))
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  # The one who came says the other did not. One side's word, so the other is
  # told at once and can report it if it is untrue; it closes the challenge and
  # counts against the absent player's turn-up.
  def no_show
    return render_invalid_state unless @challenge.no_show_reportable_by?(current_user)

    absent = @challenge.opponent_for(current_user)
    @challenge.update!(status: :no_show, no_show_user: absent, no_show_reported_at: Time.current)
    Notification.create_safely(absent, :no_show_reported, common_payload.merge(
      scheduled_for: @challenge.scheduled_for.iso8601
    ))
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  private

  def common_payload
    {
      challenge_id: @challenge.id,
      actor_full_name: current_user.full_name || current_user.email,
      sport_name: @challenge.sport.name(:en)
    }
  end

  def set_challenge
    @challenge = Challenge.involving(current_user).find(params[:id])
  end

  def challenge_params
    params.require(:challenge).permit(:opponent_id, :sport_id, :scheduled_for, :location, :message, :ladder_id, :rated)
  end

  def render_forbidden
    render json: { error: I18n.t("errors.forbidden", default: "Forbidden") }, status: :forbidden
  end

  def render_invalid_state
    render json: { error: I18n.t("errors.invalid_state", default: "Invalid state for this action") }, status: :unprocessable_entity
  end
end
