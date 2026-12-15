module Site
  # The rating table (the app's first tab): the podium, the table, the city
  # and "my level" filters, the players still calibrating, and where the
  # viewer stands. Every number is Leaderboard's, as for GET /players.
  class RatingController < SiteController
    PER_PAGE = 50

    def index
      @section  = :rating
      @standing = params[:standing] == "calibrating" ? "calibrating" : "ranked"
      @cities   = Cities.for_locale(I18n.locale)
      @city     = params[:city].presence_in(Cities::ALL)
      @mine     = current_player.ratings.find_by(sport: tennis)
      @my_level = params[:level] == "mine" && @mine&.ntrp.present?
      @page     = [ params[:page].to_i, 1 ].max

      board = Leaderboard.new(viewer: current_player, sport: tennis, city: @city, level: (@mine.ntrp if @my_level))
      @board = board.page(standing: @standing, page: @page, per_page: PER_PAGE)
    end

    # How the rating works (the app's rating.tsx): the same sections.
    def how
      @section  = :rating
      @sections = Array(I18n.t("app.rating.sections"))
    end
  end
end
