module Site
  # «Кто свободен» (the app's (tabs)/games.tsx and games/new.tsx): the feed
  # under the "I want to play tonight" filters, the viewer's own postings,
  # posting, answering and taking one down. OpenGameFeed, OpenGame#answer and
  # #take_down! and the model's validations, as for the API's /open_games.
  class GamesController < SiteController
    limit_per_player :create, to: 10, within: 1.hour
    limit_per_player :respond, to: 20, within: 1.hour

    def index
      @section = :free
      @cities = Cities.for_locale(I18n.locale)
      # The player's own city until they pick another or "all" (city=).
      @city = (params.key?(:city) ? params[:city] : current_player.city).presence_in(Cities::ALL)
      @window = params[:when].presence_in(OpenGameFeed::WINDOWS)
      @court_ids = params[:courts].to_s.split(",").filter_map { |id| Integer(id, exception: false) }
      @level_mine = params[:level] == "mine"
      @near = OpenGameFeed.parse_near(params[:near])
      @courts = Court.active.in_city(@city).order(:name).to_a

      feed = OpenGameFeed.new(viewer: current_player, sport: tennis)
      @mine = feed.mine.map { |g| feed.serialize(g).with_indifferent_access }
      @games = feed.listed(city: @city, window: @window, court_ids: @court_ids, level_mine: @level_mine, near: @near)
                   .map { |g| feed.serialize(g).with_indifferent_access }
    end

    def new
      @section = :free
      @game = OpenGame.new(city: current_player.city.presence_in(Cities::ALL) || Cities::DEFAULT, rated: true)
      form_lists
    end

    def create
      @game = current_player.open_games.build(game_params.merge(sport: tennis))
      if @game.save
        redirect_to site_games_path, notice: t("app.games.posted"), status: :see_other
      else
        @section = :free
        form_lists
        render :new, status: :unprocessable_entity
      end
    end

    def respond
      game = OpenGame.where.not(user_id: current_player.hidden_user_ids).find(params[:id])
      challenge = game.answer(current_player, message: params[:message])
      if challenge.persisted?
        back_with(notice: t("app.games.you_responded"), fallback: site_games_path)
      else
        back_with(alert: challenge.errors.full_messages.to_sentence, fallback: site_games_path)
      end
    rescue OpenGame::Refused => e
      back_with(alert: t("errors.#{e.key}"), fallback: site_games_path)
    end

    def withdraw
      game = current_player.open_games.find(params[:id])
      back_with(alert: (t("errors.invalid_state") unless game.take_down!), fallback: site_games_path)
    end

    private

    def form_lists
      @cities = Cities.for_locale(I18n.locale)
      @courts = Court.active.order(:city, :name).to_a
      @levels = Ntrp::LEVELS
      @zone = ActiveSupport::TimeZone[OpenGameFeed::TIME_ZONE]
    end

    # The time as the player typed it, in Kazakhstan's time (datetime-local
    # carries no zone).
    def game_params
      attrs = params.require(:open_game).permit(:starts_at, :city, :location, :note, :rated, :min_level, :max_level)
      attrs[:starts_at] = ActiveSupport::TimeZone[OpenGameFeed::TIME_ZONE].parse(attrs[:starts_at].to_s) if attrs[:starts_at].present?
      attrs[:min_level] = attrs[:min_level].presence
      attrs[:max_level] = attrs[:max_level].presence
      attrs
    end
  end
end
