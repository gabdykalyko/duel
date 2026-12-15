module Site
  # A weekend arena (the app's arenas/[id].tsx): what is on, checking in and
  # taking a break; the host — and only the host — starts it, enters scores,
  # cancels a game somebody did not come to, pauses a player and closes it.
  # The rules are Arena's (#check_in!, #record! and the rest), as for the
  # API's /arenas; the page refreshes itself while the arena is on.
  class ArenasController < SiteController
    before_action :set_arena
    before_action :host_only, only: [ :start, :finish, :result, :cancel_game, :pause_player ]

    def show
      @section = :rating
      @data = ArenaSerializer.new(@arena, params: { viewer: current_player, detail: true, hidden: current_player.hidden_user_ids })
                             .serializable_hash.with_indifferent_access
    end

    def check_in
      @arena.check_in!(current_player)
      back
    rescue Arena::NotNow
      back(t("errors.arena_closed"))
    rescue Arena::HostDoesNotPlay
      back(t("errors.arena_host_plays"))
    end

    def pause
      @arena.pause!(current_player, paused?)
      back
    end

    def start
      @arena.start!
      back
    rescue Arena::NotNow
      back(t("errors.invalid_state"))
    end

    def finish
      @arena.finish!(force: true)
      back
    end

    # The score as the host types it: "6:4" or "6:4 3:6 10:8", first name first.
    def result
      sets = read_score(params[:score]) or return back(t("app.arena.bad_score"))

      @arena.record!(@arena.games.find(params[:game_id]), sets)
      back
    rescue Arena::NotNow
      back(t("errors.invalid_state"))
    rescue ArgumentError
      back(t("errors.arena_no_winner"))
    end

    # `absent_id`: who did not come — they go on a break.
    def cancel_game
      @arena.cancel!(@arena.games.find(params[:game_id]), absent_id: params[:absent_id].presence&.to_i)
      back
    rescue Arena::NotNow, ArgumentError
      back(t("errors.invalid_state"))
    end

    def pause_player
      @arena.pause!(User.find(params[:user_id]), paused?)
      back
    end

    private

    def set_arena
      @arena = Arena.find(params[:id])
    end

    def host_only
      back(t("errors.forbidden")) unless @arena.hosted_by?(current_player)
    end

    def paused? = ActiveModel::Type::Boolean.new.cast(params[:paused]) || false

    def back(alert = nil)
      redirect_to site_arena_path(@arena), status: :see_other, flash: { alert: alert }.compact
    end

    # The app's parseSets: sets apart by spaces or commas, each "6:4" or "6-4".
    def read_score(text)
      parts = text.to_s.strip.split(/[\s,;]+/)
      return nil if parts.empty?

      parts.map { |part| part.match(/\A(\d{1,2})[:\-–](\d{1,2})\z/)&.captures or return nil }
    end
  end
end
