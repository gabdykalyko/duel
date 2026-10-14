class MatchesController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :share, to: 30, within: 1.hour
  before_action :set_match, only: [ :show, :confirm, :dispute, :correct, :share, :feedback ]

  def index
    matches = Match.involving(current_user)
                   .includes(:player1, :player2, :winner, :sport, :feedbacks)
                   .order(played_at: :desc)
    render json: { matches: matches.map { |m| serialize(m) } }
  end

  def show
    render json: { match: serialize(@match) }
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
      status:       :reported,
      # Known from the start, so both clients can say so before it confirms.
      rating_outcome: challenge.rated ? :pending : :friendly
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
      render json: { match: serialize(match) }, status: :created
    else
      render json: { errors: match.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # A link to this result for WhatsApp or Telegram, made by one of the two
  # players and carrying their own rating change. Asking again returns the
  # same link.
  def share
    return render_invalid_state unless @match.status_confirmed?

    share = MatchShare.find_or_create_by!(match: @match, user: current_user)
    card = MatchCard.new(share)
    render json: { share: { url: share.url, image_url: "#{share.url}/card.png", message: card.message } }
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  # "Would you play them again?" — private to the one answering; can be changed.
  def feedback
    return render_invalid_state unless @match.status_confirmed?

    again = ActiveModel::Type::Boolean.new.cast(params[:again])
    return render_invalid_state if again.nil?

    @match.feedbacks.find_or_initialize_by(user: current_user).update!(again: again)
    render json: { match: serialize(@match.reload) }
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
    render json: { match: serialize(@match) }
  end

  def dispute
    return render_forbidden if @match.reporter_id == current_user.id

    # A second dispute means the reporter already had their correction and the
    # two of them still disagree. Nothing more to try: write the match off.
    already_corrected = @match.corrected_at.present?
    return render_invalid_state unless claim_transition!(status: :disputed, disputed_at: Time.current)

    if already_corrected
      MatchVoiding.call(@match)
    else
      MatchDisputeExpiryJob.set(wait_until: @match.void_at).perform_later(@match.id)
      Notification.create_safely(@match.reporter, :match_disputed, {
        match_id: @match.id,
        challenge_id: @match.challenge_id,
        actor_full_name: current_user.full_name || current_user.email
      })
    end

    render json: { match: serialize(@match.reload) }
  end

  # PATCH /matches/:id/correct — the reporter's one chance to fix the score.
  # Sends the match back to `reported` with a fresh 48h clock, so the opponent
  # answers the corrected version rather than the original.
  def correct
    return render_forbidden unless @match.correctable_by?(current_user)

    corrected = Match.transaction do
      @match.lock!
      next false unless @match.correctable_by?(current_user)

      @match.assign_attributes(
        winner_id:    match_params[:winner_id] || @match.winner_id,
        score_data:   match_params[:score_data]&.to_h || @match.score_data,
        played_at:    match_params[:played_at] || @match.played_at,
        status:       :reported,
        reported_at:  Time.current,
        corrected_at: Time.current,
        disputed_at:  nil
      )
      @match.save
    end

    return render json: { errors: @match.errors.full_messages }, status: :unprocessable_entity unless corrected

    MatchAutoConfirmJob.set(wait_until: @match.auto_confirm_at).perform_later(@match.id)
    Notification.create_safely(@match.opponent_of(current_user), :match_corrected, {
      match_id: @match.id,
      challenge_id: @match.challenge_id,
      actor_full_name: current_user.full_name || current_user.email
    })
    render json: { match: serialize(@match.reload) }
  end

  private

  # The viewer goes along so the payload carries their own answer to "would
  # you play them again?" and nobody else's.
  def serialize(match)
    MatchSerializer.new(match, params: { viewer: current_user }).serializable_hash
  end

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
