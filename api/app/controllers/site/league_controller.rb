module Site
  # The league (the app's league.tsx): seasons on and the viewer's last one,
  # signing up and withdrawing, the tables, the viewer's season in numbers and
  # its share link, and the weekend arenas. League::Season (.shown_to, #withdraw, #recap_card_for)
  # and the entry's validations, as for the API's /league.
  class LeagueController < SiteController
    limit_per_player :share, to: 30, within: 1.hour
    before_action :set_season, except: :index

    def index
      @section = :rating
      seasons = League::Season.shown_to(current_player, sport: tennis).to_a
      # The player's own city first: a season elsewhere is something to know
      # about, not something to sign up for by mistake.
      seasons = seasons.each_with_index.sort_by { |s, i| [ s.city == current_player.city ? 0 : 1, i ] }.map(&:first)
      @seasons = seasons.map { |s| LeagueSeasonSerializer.new(s, params: { viewer: current_player }).serializable_hash }
      @recaps = seasons.each_with_object({}) do |season, recaps|
        next if season.status_registration? || !season.in_a_division?(current_player)

        recap = Recap.new(current_player, sport: season.sport, season: season).to_h
        recaps[season.id] = recap.with_indifferent_access if recap[:matches].positive?
      end
      @shared = flash[:shared]
      @arenas = arenas
    end

    def join
      entry = @season.entries.build(user: current_player)
      back_with(alert: (entry.errors.full_messages.to_sentence unless entry.save), fallback: site_league_path)
    rescue ActiveRecord::RecordNotUnique
      back_with(fallback: site_league_path)
    end

    def leave
      back_with(alert: (t("errors.league_started") unless @season.withdraw(current_player)), fallback: site_league_path)
    end

    # The link for WhatsApp or Telegram; the page shows it under the season.
    def share
      card = @season.recap_card_for(current_player)
      return back_with(alert: t("errors.invalid_state"), fallback: site_league_path) unless card

      flash[:shared] = { "season_id" => @season.id, "url" => card.share.url, "message" => card.message }
      redirect_to site_league_path(anchor: "season-#{@season.id}"), status: :see_other
    end

    private

    # Weekend arenas on, soon or just finished, the player's city first (the
    # app's Arenas on its league screen).
    def arenas
      Arena.current.where(sport: tennis).includes(:players, host: { photo_attachment: :blob }).order(:starts_at).to_a
           .sort_by { |a| [ a.city == current_player.city ? 0 : 1, a.starts_at ] }
           .map { |a| ArenaSerializer.new(a, params: { viewer: current_player }).serializable_hash.with_indifferent_access }
    end

    def set_season
      @season = League::Season.find(params[:id])
    end
  end
end
