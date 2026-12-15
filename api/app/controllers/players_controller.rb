class PlayersController < ApplicationController
  # The list shows real names, cities and districts. Anyone could walk it
  # without an account, which in a single-city community is a safety problem,
  # not a marketing one. See InvitesController for the one public card.
  before_action :authenticate_user!

  PER_PAGE = 25
  MAX_PER_PAGE = 100

  # The card and its rules are PlayerCard's, shared with the site.
  def show
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    card = PlayerCard.find(params[:id], viewer: current_user, sport: sport)
    render json: { player: card.to_h, meta: { sport: SportSerializer.new(sport).serializable_hash } }
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  # The table and its rules are Leaderboard's, shared with the site.
  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    board = Leaderboard.new(viewer: current_user, sport: sport,
                            level: params[:level], city: params[:city], district: params[:district])

    page     = [ params.fetch(:page, 1).to_i, 1 ].max
    per_page = [ [ params.fetch(:per_page, PER_PAGE).to_i, MAX_PER_PAGE ].min, 1 ].max

    render json: board.page(standing: params[:standing], page: page, per_page: per_page)
  end
end
