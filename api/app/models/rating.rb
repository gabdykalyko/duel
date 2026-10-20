class Rating < ApplicationRecord
  belongs_to :user
  belongs_to :sport

  # The NTRP level a player named before they had results (see Ntrp), as
  # "3.5"; stored as tenths.
  attribute :self_declared_level, Ntrp::Type.new
  validates :self_declared_level, inclusion: { in: Ntrp::LEVELS }, allow_nil: true

  validates :user_id, uniqueness: { scope: :sport_id }
  validates :mu, :rd, :volatility, :matches_played, presence: true

  # Confirmed matches before the number means anything. Until then Glicko-2 is
  # still guessing: a first win can move a new player by about 170 points,
  # and showing that as a settled rating is the number lying about itself.
  PROVISIONAL_AFTER = 5


  # A rating nobody has tested in a while is less certain, and Glicko-2 says by
  # how much: the deviation grows with the volatility for every rating period
  # that passes without a game. Lichess's period length, tuned so a settled
  # deviation of 60 drifts to about 110 over a year of absence.
  # https://github.com/lichess-org/lila/blob/master/modules/rating/src/main/Glicko.scala
  RD_PERIODS_PER_DAY = 0.21436
  MAX_RD = 350.0
  GLICKO2_SCALE = 173.7178

  # The deviation as of `at`: what the stored one has become since the rating
  # last moved. The stored value is only ever replaced by a recalculation, so
  # an absence costs nothing until the player comes back — and then counts.
  def current_rd(at = Time.current)
    return rd if last_rated_at.nil? || at <= last_rated_at

    periods = (at - last_rated_at) / 1.day * RD_PERIODS_PER_DAY
    phi = rd / GLICKO2_SCALE
    [ GLICKO2_SCALE * Math.sqrt(phi**2 + volatility**2 * periods), MAX_RD ].min
  end

  # The deviation as a percentage a player can read: 0% for a stranger at
  # RD 350, 100% at RD 50, about where a regular's settles (DUPR and UTR show
  # the same idea as a "reliability" figure).
  RELIABLE_RD = 50.0

  def reliability
    ((MAX_RD - current_rd) / (MAX_RD - RELIABLE_RD) * 100).clamp(0, 100).round
  end

  # Glicko's expected score: the chance `mine` beats `theirs`, with both
  # deviations widening the bell. Between 35% and 65% is a game either could
  # win — WTN's "game zone".
  EVEN_CHANCE = (0.35..0.65)

  def self.win_chance(mine, theirs)
    q = Math.log(10) / 400
    combined_rd = Math.sqrt(mine.current_rd**2 + theirs.current_rd**2)
    g = 1 / Math.sqrt(1 + 3 * q**2 * combined_rd**2 / Math::PI**2)
    1 / (1 + 10**(-g * (mine.mu - theirs.mu) / 400))
  end

  def self.even?(mine, theirs)
    EVEN_CHANCE.cover?(win_chance(mine, theirs))
  end

  # The NTRP level to show: the one the player named while the rating is
  # still a guess, the band the rating falls in once it is not. Nil for a
  # provisional player who named none.
  def ntrp
    provisional? ? self_declared_level : Ntrp.for_mu(mu)
  end

  # What players see: the rating on the NTRP scale (Ntrp.scale), e.g. 3.79.
  def display_score
    Ntrp.scale(mu)
  end

  def provisional?
    matches_played < PROVISIONAL_AFTER
  end

  def matches_to_calibrate
    [ PROVISIONAL_AFTER - matches_played, 0 ].max
  end

  # The score clients are allowed to render. Nil while provisional, so no client
  # can accidentally present a guess as a rating.
  def public_score
    provisional? ? nil : display_score
  end

  # How sure the system is, read off the deviation as it stands today.
  def confidence
    rd = current_rd
    return "low"    if rd > 200
    return "medium" if rd > 100
    "high"
  end

  # A named level may seed the rating only while it is still provisional; once
  # real results exist they, not an opinion, decide where you stand. It sets
  # mu to the middle of that NTRP band and leaves the deviation wide open.
  def apply_self_declared_level!(level)
    key = Ntrp.normalize(level)
    raise ArgumentError, "unknown level: #{level}" unless key
    return false unless provisional?

    update!(self_declared_level: key, mu: Ntrp.starting_mu(key))
    true
  end
end
