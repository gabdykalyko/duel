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
    render json: { ladders: ladders.map { |l| serialize(l, hidden) } }
  end

  def join
    return render_error(:ladder_closed) unless @ladder.active?

    @ladder.join!(current_user)
    render json: { ladder: serialize(fresh) }, status: :created
  end

  # Going away (`away_days`, 1 to Ladder::MAX_AWAY in days) or coming back (0).
  # Not while a ladder challenge is open: away is not a way to dodge one.
  def update
    rung = @ladder.rungs.find_by!(user: current_user)
    days = params.require(:rung)[:away_days].to_i
    max  = (Ladder::MAX_AWAY / 1.day).to_i

    error = @ladder.with_lock do
      if days.zero?
        rung.update!(away_until: nil) && nil
      elsif !days.between?(1, max)
        I18n.t("errors.ladder_away_days", days: max)
      elsif @ladder.busy_user_ids.include?(current_user.id)
        I18n.t("errors.ladder_busy")
      else
        rung.update!(away_until: days.days.from_now) && nil
      end
    end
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

  def serialize(ladder, hidden = current_user.hidden_user_ids)
    LadderSerializer.new(ladder, params: { viewer: current_user, hidden: hidden }).serializable_hash
  end

  def render_error(key)
    render json: { error: I18n.t("activerecord.errors.messages.#{key}") }, status: :unprocessable_entity
  end
end
