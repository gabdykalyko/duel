class MatchesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_match, only: [ :show, :confirm, :dispute ]

  def index
    matches = Match.involving(current_user)
                   .includes(:player1, :player2, :winner, :sport)
                   .order(played_at: :desc)
    render json: { matches: matches.map { |m| MatchSerializer.new(m).serializable_hash } }
  end

  def show
    render json: { match: MatchSerializer.new(@match).serializable_hash }
  end

  def create
    challenge = current_user.challenges.find(params[:challenge_id])
    return render_invalid_state unless challenge.status_accepted?

    match = Match.new(
      challenge:    challenge,
      sport:        challenge.sport,
      player1:      challenge.challenger,
      player2:      challenge.opponent,
      winner_id:    match_params[:winner_id],
      reporter:     current_user,
      played_at:    match_params[:played_at] || Time.current,
      reported_at:  Time.current,
      score_data:   match_params[:score_data]&.to_h,
      status:       :reported
    )

    if match.save
      challenge.update!(status: :played)
      MatchAutoConfirmJob.set(wait_until: match.auto_confirm_at).perform_later(match.id)
      other = match.opponent_of(current_user)
      Notification.create_safely(other, :match_reported, {
        match_id: match.id,
        challenge_id: challenge.id,
        actor_full_name: current_user.full_name || current_user.email,
        you_won: match.winner_id == other.id
      })
      render json: { match: MatchSerializer.new(match).serializable_hash }, status: :created
    else
      render json: { errors: match.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def confirm
    return render_forbidden if @match.reporter_id == current_user.id
    return render_invalid_state unless claim_transition!(status: :confirmed, confirmed_at: Time.current)

    RatingRecalculationJob.perform_later(@match.id)
    Notification.create_safely(@match.reporter, :match_confirmed, {
      match_id: @match.id,
      challenge_id: @match.challenge_id,
      actor_full_name: current_user.full_name || current_user.email,
      you_won: @match.winner_id == @match.reporter_id
    })
    render json: { match: MatchSerializer.new(@match).serializable_hash }
  end

  def dispute
    return render_forbidden if @match.reporter_id == current_user.id
    return render_invalid_state unless claim_transition!(status: :disputed)
    Notification.create_safely(@match.reporter, :match_disputed, {
      match_id: @match.id,
      challenge_id: @match.challenge_id,
      actor_full_name: current_user.full_name || current_user.email
    })
    render json: { match: MatchSerializer.new(@match).serializable_hash }
  end

  private

  def set_match
    @match = Match.involving(current_user).find(params[:id])
  end

  # Leaves `reported` exactly once, so two racing requests — or a confirm that
  # lands at the same moment as MatchAutoConfirmJob — cannot both fire the
  # notification and queue a recalculation.
  def claim_transition!(attributes)
    Match.transaction do
      @match.lock!
      next false unless @match.status_reported?
      @match.update!(attributes)
      true
    end
  end

  def match_params
    params.require(:match).permit(:winner_id, :played_at, score_data: {})
  end

  def render_forbidden
    render json: { error: I18n.t("errors.forbidden", default: "Forbidden") }, status: :forbidden
  end

  def render_invalid_state
    render json: { error: I18n.t("errors.invalid_state", default: "Invalid state for this action") }, status: :unprocessable_entity
  end
end
