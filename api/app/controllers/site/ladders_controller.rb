module Site
  # Club ladders (the app's Ladders.tsx): the list, getting on and off, going
  # away, and challenging somebody above. The rules are the models' — Ladder
  # (#join!, #set_away, #leave!, #refusal through Challenge's validation) and
  # Challenge.issue — as for the API's /ladders and POST /challenges.
  class LaddersController < SiteController
    limit_per_player :challenge, to: 20, within: 1.hour
    before_action :set_ladder, except: :index

    def index
      @section = :rating
      hidden = current_player.hidden_user_ids
      passed = current_player.ladder_passed_ids
      ladders = Ladder.active.where(sport: tennis).includes(:sport, rungs: { user: { photo_attachment: :blob } }).to_a
      ladders.sort_by! { |l| [ l.city == current_player.city ? 0 : 1, l.name ] }
      @ladders = ladders.map { |l| LadderSerializer.new(l, params: { viewer: current_player, hidden: hidden, passed: passed }).serializable_hash }
    end

    def join
      return back_with(alert: t("activerecord.errors.messages.ladder_closed"), fallback: site_ladders_path) unless @ladder.active?

      @ladder.join!(current_player)
      back_with(fallback: site_ladders_path)
    end

    def away
      error = @ladder.set_away(current_player, params[:away_days])
      back_with(alert: error, fallback: site_ladders_path)
    end

    def leave
      @ladder.leave!(current_player)
      back_with(fallback: site_ladders_path)
    end

    def challenge
      challenge = Challenge.issue(current_player, { opponent_id: params[:opponent_id], ladder_id: @ladder.id })
      if challenge.persisted?
        # The ladder shows it ("У вас идёт вызов"), with the way to the games.
        back_with(notice: t("app.challenges.sent"), fallback: site_ladders_path)
      else
        back_with(alert: challenge.errors.full_messages.to_sentence, fallback: site_ladders_path)
      end
    rescue Challenge::Blocked
      back_with(alert: t("errors.challenge_blocked"), fallback: site_ladders_path)
    end

    private

    def set_ladder
      @ladder = Ladder.find(params[:id])
    end
  end
end
