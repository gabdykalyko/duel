class SportsController < ApplicationController
  def index
    sports = Sport.active.order(:slug)
    render json: { sports: sports.map { |s| SportSerializer.new(s).serializable_hash } }
  end
end
