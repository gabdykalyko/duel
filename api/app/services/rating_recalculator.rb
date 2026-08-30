class RatingRecalculator
  TAU = 0.5 # Glicko-2 system constant — controls volatility change rate

  # If the rating gap between players exceeds this many mu-points, the match is
  # still saved but doesn't change either rating. Anti-sandbag (DUPR-inspired):
  # a 1500-rated player can't farm rating points off a 2200-rated friend.
  RATING_GAP_CAP = 400

  def self.call(match)
    new(match).call
  end

  def initialize(match)
    @match = match
  end

  # Runs at most once per match. A manual confirm racing the 48h auto-confirm can
  # queue two recalculations, and a retried job is a third; without the lock and
  # the rating_outcome check each one moved the ratings again and counted the
  # match a second time.
  def call
    Match.transaction do
      @match.lock!

      next false unless @match.status_confirmed?
      next false unless @match.rating_outcome_pending?

      p1_rating, p2_rating = locked_ratings

      if (p1_rating.mu - p2_rating.mu).abs > RATING_GAP_CAP
        @match.update!(rating_outcome: :skipped_gap)
        next false
      end

      glicko_p1 = build_glicko_player(p1_rating)
      glicko_p2 = build_glicko_player(p2_rating)

      period = Glicko2::RatingPeriod.new([ glicko_p1, glicko_p2 ])
      period.game([ p1_rating, p2_rating ], ranks)

      next_period = period.generate_next(TAU)

      apply_new_rating!(p1_rating, next_period.player(p1_rating))
      apply_new_rating!(p2_rating, next_period.player(p2_rating))
      @match.update!(rating_outcome: :applied)

      true
    end
  end

  private

  # Two matches sharing a player would otherwise read the same mu and one of the
  # writes would be lost. Locked in id order so concurrent pairs cannot deadlock
  # against each other.
  def locked_ratings
    ratings = [
      @match.player1.rating_for(@match.sport),
      @match.player2.rating_for(@match.sport)
    ]
    ratings.sort_by(&:id).each(&:lock!)
    ratings
  end

  def build_glicko_player(rating)
    Glicko2::Player.new(
      Glicko2::Rating.new(rating.mu, rating.rd, rating.volatility),
      rating
    )
  end

  # Ranks: lower is better. [1, 2] means p1 ranked 1st (winner), p2 ranked 2nd.
  def ranks
    @match.winner_id == @match.player1_id ? [ 1, 2 ] : [ 2, 1 ]
  end

  def apply_new_rating!(rating, glicko_player)
    rating.update!(
      mu: glicko_player.mean,
      rd: glicko_player.sd,
      volatility: glicko_player.volatility,
      matches_played: rating.matches_played + 1
    )
  end
end
