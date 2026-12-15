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

  # The rules are Match's (.report, #confirm_by! and the rest), shared with
  # the site's «Игры».
  def create
    challenge = current_user.challenges.find(params[:challenge_id])
    match = Match.report(challenge, current_user, match_params)
    if match.persisted?
      render json: { match: serialize(match) }, status: :created
    else
      render json: { errors: match.errors.full_messages }, status: :unprocessable_entity
    end
  rescue ActionRefused => e
    refuse(e)
  end

  # A link to this result for WhatsApp or Telegram, made by one of the two
  # players and carrying their own rating change. Asking again returns the
  # same link.
  def share
    share = @match.share_for(current_user)
    card = MatchCard.new(share)
    render json: { share: { url: share.url, image_url: "#{share.url}/card.png", message: card.message } }
  rescue ActionRefused => e
    refuse(e)
  end

  # "Would you play them again?" — private to the one answering; can be changed.
  def feedback
    act { @match.answer_again!(current_user, ActiveModel::Type::Boolean.new.cast(params[:again])) }
  end

  def confirm
    act { @match.confirm_by!(current_user) }
  end

  def dispute
    act { @match.dispute_by!(current_user) }
  end

  # PATCH /matches/:id/correct — the reporter's one chance to fix the score.
  def correct
    act { @match.correct_by(current_user, match_params) }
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

  def act
    if yield == false
      render json: { errors: @match.errors.full_messages }, status: :unprocessable_entity
    else
      render json: { match: serialize(@match) }
    end
  rescue ActionRefused => e
    refuse(e)
  end

  def refuse(error)
    render json: { error: error.message_for_people }, status: error.forbidden? ? :forbidden : :unprocessable_entity
  end

  def match_params
    params.require(:match).permit(:winner_id, :played_at, score_data: {})
  end
end
