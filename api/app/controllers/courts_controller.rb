# Public on purpose: a court list is the one thing worth seeing before signing
# up — it says the product knows the city. It carries no personal data.
class CourtsController < ApplicationController
  def index
    courts = Court.active.in_city(params[:city]).order(:city, :name)
    render json: { courts: courts.map { |c| CourtSerializer.new(c).serializable_hash } }
  end
end
