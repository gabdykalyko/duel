# Small rituals: a note to a player at the moments that matter in a rating's
# life — the first match, the end of calibration, the tenth, the first win over
# somebody clearly stronger, coming back after a long break. Each one at most
# once per player, told in their own language through the ordinary
# notifications. Run after a match has moved ratings (RatingRecalculator).
class Milestones
  KINDS = %w[first_match calibrated tenth_match upset welcome_back].freeze

  # A win over somebody this far above you counts as an upset.
  UPSET_GAP = 150
  # A break this long makes the next match a return.
  BREAK = 30.days

  def self.after(match)
    new(match).announce
  end

  def initialize(match)
    @match = match
  end

  def announce
    %w[player1 player2].each do |slot|
      change = @match.rating_changes[slot]
      next if change.blank?

      player = @match.public_send(slot)
      other  = @match.rating_changes[slot == "player1" ? "player2" : "player1"]
      played = change["matches_played_before"].to_i + 1

      reached(player, "first_match") if played == 1
      reached(player, "calibrated", score: Ntrp.scale(change["mu_after"])) if played == Rating::PROVISIONAL_AFTER
      reached(player, "tenth_match") if played == 10

      # Only between two calibrated ratings: while either is still a guess, a
      # gap of 300 after one match means nothing.
      calibrated = other && [ change, other ].all? { |c| c["matches_played_before"].to_i >= Rating::PROVISIONAL_AFTER }
      if @match.winner_id == player.id && calibrated && other["mu_before"] - change["mu_before"] >= UPSET_GAP
        reached(player, "upset", gap: Ntrp.scale_delta(other["mu_before"] - change["mu_before"]))
      end

      last = change["last_rated_at_before"].presence && Time.zone.parse(change["last_rated_at_before"])
      reached(player, "welcome_back", days: ((@match.played_at - last) / 1.day).floor) if last && @match.played_at - last >= BREAK
    end
  end

  private

  # Once per player and kind — a return can happen again, but a ritual that
  # repeats stops being one.
  def reached(player, kind, **data)
    return if player.notifications.kind_milestone.where("data->>'milestone' = ?", kind).exists?

    Notification.create_safely(player, :milestone, data.merge(milestone: kind, match_id: @match.id))
  end
end
