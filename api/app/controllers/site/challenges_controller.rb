module Site
  # «Игры» (the app's (tabs)/challenges.tsx): the viewer's challenges, sorted
  # by whose move it is, with their results; answering, calling off, setting
  # the time, "I'll be there" and "they did not come". The rules are
  # Challenge's (#accept_by! and the rest), as for the API's /challenges.
  class ChallengesController < SiteController
    before_action :set_challenge, except: :index

    def index
      @section = :games
      @cards = GameCard.for(current_player)
      @courts = Court.active.in_city(current_player.city.presence_in(Cities::ALL)).order(:name).to_a
      @league = league_banner
      @shared = flash[:shared]
    end

    # An old link to one challenge (a notification, the app's web build).
    def show
      redirect_to site_challenges_path(anchor: "challenge-#{@challenge.id}")
    end

    def accept = act { @challenge.accept_by!(current_player) }
    def decline = act { @challenge.decline_by!(current_player) }
    def cancel = act { @challenge.cancel_by!(current_player) }
    def attend = act { @challenge.attend_by!(current_player) }
    def no_show = act { @challenge.report_no_show_by!(current_player) }

    # The time comes from datetime-local, which is Almaty's wall clock.
    def schedule
      at = ActiveSupport::TimeZone[SiteHelper::ZONE].parse(params[:scheduled_for].to_s) if params[:scheduled_for].present?
      act { @challenge.schedule_by(current_player, at: at, location: params[:location]) }
    end

    private

    def set_challenge
      @challenge = Challenge.involving(current_player).find(params[:id])
    end

    # Back to the card, with the model's refusal or its errors.
    def act
      alert = @challenge.errors.full_messages.to_sentence if yield == false
      back(alert)
    rescue ActionRefused => e
      back(e.message_for_people)
    end

    def back(alert)
      redirect_to site_challenges_path(anchor: "challenge-#{@challenge.id}"), status: :see_other, flash: { alert: alert }.compact
    end

    # One line on top: the season the player is in, one open for sign-up in
    # their city, or the last one they finished (the app's LeagueBanner).
    def league_banner
      seasons = League::Season.shown_to(current_player, sport: tennis).map do |s|
        LeagueSeasonSerializer.new(s, params: { viewer: current_player }).serializable_hash.with_indifferent_access
      end
      mine = seasons.find { |s| s[:my_entry] && s[:status] == "active" }
      open = seasons.find { |s| s[:status] == "registration" && (s[:city] == current_player.city || s[:my_entry]) }
      done = seasons.find { |s| s[:status] == "finished" && s.dig(:my_entry, :final_place) }
      season = mine || open || done or return nil

      key = mine ? "banner_active" : open ? "banner_open" : "banner_finished"
      t("app.league.#{key}", name: season[:name], place: season.dig(:my_entry, :final_place))
    end
  end
end
