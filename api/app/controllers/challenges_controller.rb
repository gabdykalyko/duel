class ChallengesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_challenge, only: [ :show, :accept, :decline, :cancel ]

  def index
    challenges = current_user.challenges
    challenges = challenges.where(status: params[:status]) if params[:status].present?

    challenges = challenges.includes(:challenger, :opponent, :sport).order(created_at: :desc)
    render json: { challenges: challenges.map { |c| ChallengeSerializer.new(c).serializable_hash } }
  end

  def show
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  def create
    opponent = User.find_by(id: challenge_params[:opponent_id])
    if opponent && (current_user.blocked?(opponent) || current_user.blocked_by?(opponent))
      return render json: { error: I18n.t("errors.challenge_blocked", default: "Can't challenge this user") }, status: :forbidden
    end

    challenge = current_user.challenges_sent.build(challenge_params)
    challenge.proposed_at = Time.current
    if challenge.save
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
        @challenge.update!(status: :accepted)
      end
      return render_invalid_state if declined.nil?
      OpenGame.tell_closed(declined, current_user)
    else
      @challenge.update!(status: :accepted)
    end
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

  def cancel
    return render_forbidden unless @challenge.challenger_id == current_user.id
    return render_invalid_state unless @challenge.status_pending? || @challenge.status_accepted?
    was_accepted = @challenge.status_accepted?
    @challenge.update!(status: :cancelled)
    # The responder who took a posting backed out — put the slot back up.
    @challenge.open_game&.reopen! if was_accepted
    Notification.create_safely(@challenge.opponent, :challenge_cancelled, common_payload)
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
    params.require(:challenge).permit(:opponent_id, :sport_id, :scheduled_for, :location, :message)
  end

  def render_forbidden
    render json: { error: I18n.t("errors.forbidden", default: "Forbidden") }, status: :forbidden
  end

  def render_invalid_state
    render json: { error: I18n.t("errors.invalid_state", default: "Invalid state for this action") }, status: :unprocessable_entity
  end
end
