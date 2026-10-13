# A player's year in numbers: what they played, how far the rating moved, the
# courts, the opponent they met most, the longest match, the best win. Read
# from confirmed matches and the before/after each one keeps.
class Recap
  def initialize(user, year:, sport:)
    @user = user
    @year = year
    @sport = sport
  end

  def to_h
    return { year: @year, matches: 0 } if matches.empty?

    {
      year:         @year,
      matches:      matches.size,
      wins:         wins.size,
      losses:       matches.size - wins.size,
      rating:       rating_span,
      courts:       courts,
      top_opponent: top_opponent,
      longest:      longest,
      best_win:     best_win
    }
  end

  private

  def matches
    @matches ||= Match.involving(@user).status_confirmed.where(sport: @sport)
                      .where(played_at: Time.zone.local(@year).all_year)
                      .includes(:challenge, :player1, :player2).order(:played_at).to_a
  end

  def wins = matches.select { |m| m.winner_id == @user.id }
  def slot(m) = m.player1_id == @user.id ? "player1" : "player2"
  def other_slot(m) = m.player1_id == @user.id ? "player2" : "player1"
  def opponent(m) = m.player1_id == @user.id ? m.player2 : m.player1

  def public_user(u) = PublicUserSerializer.new(u).serializable_hash

  # From the first rated match of the year to the last; nil until the rating is
  # public, so the recap shows no number the leaderboard would not.
  def rating_span
    rated = matches.select { |m| m.rating_changes[slot(m)].present? }
    return nil if rated.empty? || @user.rating_for(@sport).provisional?

    first = rated.first.rating_changes[slot(rated.first)]
    last  = rated.last.rating_changes[slot(rated.last)]
    { from: first["mu_before"].round, to: last["mu_after"].round, delta: last["mu_after"].round - first["mu_before"].round }
  end

  def courts
    matches.filter_map { |m| m.challenge&.location.presence }.uniq.size
  end

  def top_opponent
    opp, games = matches.group_by { |m| opponent(m).id }.max_by { |_, ms| ms.size }
    return nil if games.size < 2

    { user: public_user(opponent(games.first)), matches: games.size }
  end

  def games_in(m) = Array(m.sets).sum { |a, b| a.to_i + b.to_i }

  def longest
    m = matches.max_by { |x| games_in(x) }
    return nil if m.nil? || games_in(m).zero?

    sets = Array(m.sets).map { |a, b| m.player1_id == @user.id ? [ a, b ] : [ b, a ] }
    { games: games_in(m), score: sets.map { |a, b| "#{a}:#{b}" }.join(" "), opponent: public_user(opponent(m)), won: m.winner_id == @user.id }
  end

  # The win over the highest-rated opponent relative to you, between two
  # calibrated ratings — as Milestones counts an upset.
  def best_win
    candidates = wins.filter_map do |m|
      mine, theirs = m.rating_changes.values_at(slot(m), other_slot(m))
      next unless mine && theirs
      next unless [ mine, theirs ].all? { |c| c["matches_played_before"].to_i >= Rating::PROVISIONAL_AFTER }

      gap = (theirs["mu_before"] - mine["mu_before"]).round
      [ gap, m ] if gap.positive?
    end
    gap, m = candidates.max_by(&:first)
    m && { gap: gap, opponent: public_user(opponent(m)) }
  end
end
