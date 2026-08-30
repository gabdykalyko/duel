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

  def call
    return false unless @match.status_confirmed?

    p1_rating = @match.player1.rating_for(@match.sport)
    p2_rating = @match.player2.rating_for(@match.sport)

    if (p1_rating.mu - p2_rating.mu).abs > RATING_GAP_CAP
      @match.update!(rating_outcome: :skipped_gap)
      return false
    end

    glicko_p1 = build_glicko_player(p1_rating)
    glicko_p2 = build_glicko_player(p2_rating)

    period = Glicko2::RatingPeriod.new([ glicko_p1, glicko_p2 ])
    period.game([ p1_rating, p2_rating ], ranks)

    next_period = period.generate_next(TAU)
    new_p1 = next_period.player(p1_rating)
    new_p2 = next_period.player(p2_rating)

    Rating.transaction do
      apply_new_rating!(p1_rating, new_p1)
      apply_new_rating!(p2_rating, new_p2)
      @match.update!(rating_outcome: :applied)
    end
    true
  end

  private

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
