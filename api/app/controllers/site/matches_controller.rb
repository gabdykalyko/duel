module Site
  # A result on the site's «Игры»: recording it, confirming or disputing it,
  # the one correction, "would you play them again?" and the share link. The
  # rules are Match's (.report, #confirm_by! and the rest), as for the API's
  # /matches.
  class MatchesController < SiteController
    limit_per_player :share, to: 30, within: 1.hour
    before_action :set_match, except: :create

    def create
      challenge = current_player.challenges.find(params[:id])
      score = score_data or return back_to(challenge.id, alert: t("app.matches.invalid_score"))

      match = Match.report(challenge, current_player, winner_id: params[:winner_id], score_data: score)
      back_to(challenge.id, alert: (match.errors.full_messages.to_sentence unless match.persisted?))
    rescue ActionRefused => e
      back_to(challenge.id, alert: e.message_for_people)
    end

    def confirm = act { @match.confirm_by!(current_player) }
    def dispute = act { @match.dispute_by!(current_player) }

    def correct
      score = score_data or return back_to(@match.challenge_id, alert: t("app.matches.invalid_score"))
      act { @match.correct_by(current_player, winner_id: params[:winner_id], score_data: score) }
    end

    def feedback
      act { @match.answer_again!(current_player, ActiveModel::Type::Boolean.new.cast(params[:again])) }
    end

    # The link for WhatsApp or Telegram; the page shows it under the result.
    def share
      share = @match.share_for(current_player)
      flash[:shared] = { "match_id" => @match.id, "url" => share.url, "message" => MatchCard.new(share).message }
      back_to(@match.challenge_id)
    rescue ActionRefused => e
      back_to(@match.challenge_id, alert: e.message_for_people)
    end

    private

    def set_match
      @match = Match.involving(current_player).find(params[:id])
    end

    def act
      challenge_id = @match.challenge_id
      done = yield
      back_to(challenge_id, alert: (@match.errors.full_messages.to_sentence if done == false))
    rescue ActionRefused => e
      back_to(challenge_id, alert: e.message_for_people)
    end

    def back_to(challenge_id, alert: nil)
      redirect_to site_challenges_path(anchor: challenge_id && "challenge-#{challenge_id}"),
                  status: :see_other, flash: { alert: alert }.compact
    end

    # The sets as typed, blank rows left out: nil unless at least one set is
    # two whole numbers and every filled one is (the app's check, so the
    # player reads a sentence rather than a validation error).
    def score_data
      raw = params[:sets]
      rows = (raw.respond_to?(:values) ? raw.values : Array(raw)).map { |row| [ row[:a], row[:b] ].map { |v| v.to_s.strip } }
      rows = rows.reject { |a, b| a.empty? && b.empty? }
      sets = rows.map { |pair| pair.map { |v| Integer(v, 10, exception: false) } }
      return nil if sets.empty? || sets.flatten.any? { |v| v.nil? || v.negative? }

      { "sets" => sets }
    end
  end
end
