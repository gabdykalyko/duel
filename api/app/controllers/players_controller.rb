class PlayersController < ApplicationController
  PER_PAGE = 25
  MAX_PER_PAGE = 100

  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")

    # PublicUserSerializer asks every user whether a photo is attached, so the
    # attachment + blob have to come along or the leaderboard is an N+1.
    ratings = Rating.where(sport: sport).joins(:user)
                    .includes(user: { photo_attachment: :blob })
    ratings = ratings.where(users: { show_in_leaderboard: true })

    # Hide users blocked in either direction (only when authenticated).
    if user_signed_in?
      hidden = current_user.hidden_user_ids
      ratings = ratings.where.not(users: { id: hidden }) if hidden.any?
    end

    ratings = ratings.where(self_declared_level: params[:level])    if params[:level].present?
    ratings = ratings.where(users: { district: params[:district] }) if params[:district].present?
    ratings = ratings.where(users: { city: params[:city] })         if params[:city].present?

    page     = [ params.fetch(:page, 1).to_i, 1 ].max
    per_page = [ [ params.fetch(:per_page, PER_PAGE).to_i, MAX_PER_PAGE ].min, 1 ].max

    total   = ratings.count
    ratings = ratings.order(mu: :desc).offset((page - 1) * per_page).limit(per_page)

    render json: {
      players: ratings.each_with_index.map { |rating, idx|
        {
          rank:           (page - 1) * per_page + idx + 1,
          score:          rating.display_score,
          matches_played: rating.matches_played,
          level:          rating.self_declared_level,
          user:           PublicUserSerializer.new(rating.user).serializable_hash
        }
      },
      meta: {
        page:        page,
        per_page:    per_page,
        total:       total,
        total_pages: (total / per_page.to_f).ceil,
        sport:       SportSerializer.new(sport).serializable_hash
      }
    }
  end
end
