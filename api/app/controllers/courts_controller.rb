# Public on purpose: a court list is the one thing worth seeing before signing
# up — it says the product knows the city. It carries no personal data.
#
# Signed in, each court also says whether the viewer follows it ("My courts").
class CourtsController < ApplicationController
  before_action :authenticate_user!, only: [ :follow, :unfollow ]
  include PerPlayerLimits
  limit_per_player :follow, to: 60, within: 1.hour

  def index
    courts = Court.active.in_city(params[:city]).order(:city, :name)
    followed = current_user ? current_user.court_follows.pluck(:court_id).to_set : Set.new
    render json: {
      courts: courts.map { |c| CourtSerializer.new(c).serializable_hash.merge(current_user ? { "followed" => followed.include?(c.id) } : {}) }
    }
  end

  def follow
    court = Court.active.find(params[:id])
    follow = current_user.court_follows.find_or_initialize_by(court: court)
    return render json: { errors: follow.errors.full_messages }, status: :unprocessable_entity unless follow.save

    render json: { court_id: court.id, followed: true }
  rescue ActiveRecord::RecordNotUnique
    render json: { court_id: court.id, followed: true }
  end

  def unfollow
    current_user.court_follows.where(court_id: params[:id]).delete_all
    render json: { court_id: params[:id].to_i, followed: false }
  end
end
