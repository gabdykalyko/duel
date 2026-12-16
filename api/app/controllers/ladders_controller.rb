# Club ladders from a player's side: the list, getting on and off, going away.
# Challenging somebody on one is POST /challenges with ladder_id, which is where
# Ladder#refusal is checked. Ladders themselves are created in Avo.
class LaddersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_ladder, only: [ :join, :update, :leave ]

  # Every open ladder in the sport, the viewer's city first.
  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    ladders = Ladder.active.where(sport: sport).includes(:sport, rungs: { user: { photo_attachment: :blob } }).to_a
    ladders.sort_by! { |l| [ l.city == current_user.city ? 0 : 1, l.name ] }
    hidden = current_user.hidden_user_ids
    passed = current_user.ladder_passed_ids
    render json: { ladders: ladders.map { |l| serialize(l, hidden, passed) } }
  end

  def join
    return render_error(:ladder_closed) unless @ladder.active?

    @ladder.join!(current_user)
    render json: { ladder: serialize(fresh) }, status: :created
  end

  # Going away (`away_days`, 1 to Ladder::MAX_AWAY in days) or coming back
  # (0); the rule is Ladder#set_away, shared with the site.
  def update
    error = @ladder.set_away(current_user, params.require(:rung)[:away_days])
    return render json: { error: error }, status: :unprocessable_entity if error

    render json: { ladder: serialize(fresh) }
  end

  def leave
    @ladder.leave!(current_user)
    render json: { ladder: serialize(fresh) }
  end

  private

  def set_ladder
    @ladder = Ladder.find(params[:id])
  end

  def fresh = Ladder.includes(:sport, rungs: { user: { photo_attachment: :blob } }).find(@ladder.id)

  def serialize(ladder, hidden = current_user.hidden_user_ids, passed = current_user.ladder_passed_ids)
    LadderSerializer.new(ladder, params: { viewer: current_user, hidden: hidden, passed: passed }).serializable_hash
  end

  def render_error(key)
    render json: { error: I18n.t("activerecord.errors.messages.#{key}") }, status: :unprocessable_entity
  end
end
