class RatingRecalculator
  TAU = 0.5 # Glicko-2 system constant — controls volatility change rate

  # If the rating gap between players exceeds this many mu-points, the match is
  # still saved but doesn't change either rating. Anti-sandbag (DUPR-inspired):
  # a 1500-rated player can't farm rating points off a 2200-rated friend.
  RATING_GAP_CAP = 400

  # Anti-farming: the same two players move each other's ratings at most this
  # many times in PAIR_WINDOW. A second account beaten again and again — or a
  # friend who agrees to lose — counts a few times, not every day. Played on,
  # recorded and on the tables as usual; only the ratings stay.
  MAX_RATED_PER_PAIR = 3
  PAIR_WINDOW = 7.days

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
    applied = recalculate
    # After the commit, so a milestone is never announced for a rating that
    # rolled back.
    Milestones.after(@match) if applied
    # Not tied to the ratings: a match across a 400 gap was still played there.
    CourtRegulars.after(@match)
    @match.challenge&.ladder&.settle(@match.challenge)
    applied
  end

  private

  def recalculate
    Match.transaction do
      @match.lock!

      next false unless @match.status_confirmed?
      next false unless @match.rating_outcome_pending?

      p1_rating, p2_rating = locked_ratings

      if (p1_rating.mu - p2_rating.mu).abs > RATING_GAP_CAP
        @match.update!(rating_outcome: :skipped_gap)
        next false
      end

      # The two ratings are locked, so a racing match of the same pair waits
      # here and counts this one.
      if pair_limit_reached?
        @match.update!(rating_outcome: :skipped_repeat)
        next false
      end

      glicko_p1 = build_glicko_player(p1_rating)
      glicko_p2 = build_glicko_player(p2_rating)

      period = Glicko2::RatingPeriod.new([ glicko_p1, glicko_p2 ])
      period.game([ p1_rating, p2_rating ], ranks)

      next_period = period.generate_next(TAU)

      p1_before = snapshot(p1_rating)
      p2_before = snapshot(p2_rating)
      apply_new_rating!(p1_rating, next_period.player(p1_rating))
      apply_new_rating!(p2_rating, next_period.player(p2_rating))

      # Where both players stood before and after, kept on the match: the only
      # place a "+12" can come from, and what undoing a match would restore.
      @match.update!(
        rating_outcome: :applied,
        rating_changes: {
          "player1" => change(p1_before, p1_rating),
          "player2" => change(p2_before, p2_rating)
        }
      )

      true
    end
  end


  def pair_limit_reached?
    pair = [ @match.player1_id, @match.player2_id ]
    Match.where(player1_id: pair, player2_id: pair, sport_id: @match.sport_id)
         .where.not(id: @match.id)
         .rating_outcome_applied
         .where(played_at: (@match.played_at - PAIR_WINDOW)..(@match.played_at + PAIR_WINDOW))
         .count >= MAX_RATED_PER_PAIR
  end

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

  # The gem computes on Glicko-2's internal scale, (r - 1500) / 173.7178, and
  # Glicko2::Rating.new takes values already on it. Until 13 October 2026 this
  # passed 1500 and 350 straight in, so every rating moved by a formula fed
  # numbers 173 times too large: +145 for one win at RD 90 where Glickman's
  # equations give about +30.
  #
  # The deviation is the one as of the day the game was played, not as last
  # stored: a player back after a year away is less certain than their row says.
  def build_glicko_player(rating)
    Glicko2::Player.new(
      Glicko2::Rating.from_glicko_rating(rating.mu, rating.current_rd(@match.played_at), rating.volatility),
      rating
    )
  end

  # Ranks: lower is better. [1, 2] means p1 ranked 1st (winner), p2 ranked 2nd.
  def ranks
    @match.winner_id == @match.player1_id ? [ 1, 2 ] : [ 2, 1 ]
  end

  def apply_new_rating!(rating, glicko_player)
    mu, rd = glicko_player.rating.to_glicko_rating
    rating.update!(
      mu: mu,
      rd: rd,
      volatility: glicko_player.volatility,
      matches_played: rating.matches_played + 1,
      # Matches can be confirmed out of order; the clock only moves forward.
      last_rated_at: [ rating.last_rated_at, @match.played_at ].compact.max
    )
  end

  def snapshot(rating)
    rating.slice(:mu, :rd, :volatility, :matches_played, :last_rated_at)
  end

  def change(before, rating)
    {
      "mu_before" => before["mu"], "mu_after" => rating.mu,
      "rd_before" => before["rd"], "rd_after" => rating.rd,
      "volatility_before" => before["volatility"], "volatility_after" => rating.volatility,
      "matches_played_before" => before["matches_played"],
      "last_rated_at_before" => before["last_rated_at"]&.iso8601
    }
  end
end
