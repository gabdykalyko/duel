# One game on the site's «Игры»: a challenge, its result if one was recorded,
# and whose move it is. The same questions the app's (tabs)/challenges.tsx
# answers, so both lists sort and hint alike. What may actually be done is
# the models' (Challenge#accept_by! and the rest); this only decides which
# buttons to show.
class GameCard
  TURNS = %w[you them done].freeze

  attr_reader :challenge, :match, :viewer

  def self.for(viewer, now: Time.current)
    challenges = viewer.challenges
                       .includes(:challenger, :opponent, :sport, :ladder, :open_game, league_division: :season)
                       .order(created_at: :desc).to_a
    matches = Match.where(challenge_id: challenges.map(&:id))
                   .includes(:player1, :player2, :sport, :feedbacks)
                   .index_by(&:challenge_id)
    challenges.map { |c| new(c, matches[c.id], viewer, now) }
              .each_with_index.sort_by { |card, i| [ TURNS.index(card.turn), i ] }.map(&:first)
  end

  def initialize(challenge, match, viewer, now = Time.current)
    @challenge = challenge
    @match = match
    @viewer = viewer
    @now = now
  end

  def id = challenge.id

  # The other player, as PublicUserSerializer shows them.
  def other
    @other ||= PublicUserSerializer.new(challenge.opponent_for(viewer)).serializable_hash.with_indifferent_access
  end

  def players
    [ challenge.challenger, challenge.opponent ].map { |u| PublicUserSerializer.new(u).serializable_hash.with_indifferent_access }
  end

  def mine? = challenge.challenger_id == viewer.id
  def ahead? = challenge.scheduled_for.present? && challenge.scheduled_for > @now
  def pending? = challenge.status_pending?
  def agreed? = challenge.status_accepted? && match.nil?
  def confirmed_by_me? = challenge.confirmed_by?(viewer)
  def confirmed_by_them? = challenge.confirmed_by?(challenge.opponent_for(viewer))

  def turn
    @turn ||=
      if pending? then mine? ? "them" : "you"
      elsif agreed? && ahead? then confirmed_by_me? ? "them" : "you"
      elsif agreed? then "you"
      elsif match&.status_reported? then match.reporter_id == viewer.id ? "them" : "you"
      elsif match&.status_disputed? then match.correctable_by?(viewer) ? "you" : "them"
      else "done"
      end
  end

  # The line under the status, as an app.challenges.* key.
  def hint
    if pending? then mine? ? "their_move" : "your_move"
    elsif agreed? && ahead? then confirmed_by_me? ? "game_ahead" : "confirm_attendance"
    elsif agreed? && challenge.league_division_id && challenge.scheduled_for.nil? then "agree_time"
    elsif agreed? then "report_it"
    elsif match&.status_reported? then match.reporter_id == viewer.id ? "awaiting_confirm" : "confirm_it"
    end
  end

  # Which buttons the card shows.
  def can_answer? = pending? && !mine?
  def can_attend? = agreed? && ahead? && !confirmed_by_me?
  def can_report? = agreed?
  def can_schedule? = agreed? && (challenge.scheduled_for.nil? || ahead?)
  def can_report_no_show? = challenge.no_show_reportable_by?(viewer) && challenge.time_agreed_by?(challenge.opponent_for(viewer))
  def can_cancel? = (pending? && mine?) || agreed?
  def can_confirm_result? = match&.status_reported? && match.reporter_id != viewer.id
  def can_correct? = match&.correctable_by?(viewer)

  # Inside the last day calling it off counts against turn-up; on a ladder the
  # one challenged gives the place up. Either is said before.
  def cancel_warning
    if challenge.late_to_cancel? && challenge.time_agreed_by?(viewer) then "cancel_late_confirm"
    elsif challenge.ladder_id && challenge.status_accepted? && challenge.opponent_id == viewer.id then "ladder_decline_confirm"
    end
  end

  def my_slot = match.player1_id == viewer.id ? :player1 : :player2
  def my_delta = match&.rating_delta(my_slot)
  def my_feedback = match&.feedbacks&.find { |f| f.user_id == viewer.id }&.again

  # The sets from the winner's side, so they read with "Победа: …".
  def score
    sets = match&.sets or return nil
    sets.map { |a, b| match.winner_id == match.player1_id ? "#{a}-#{b}" : "#{b}-#{a}" }.join(" · ")
  end
end
