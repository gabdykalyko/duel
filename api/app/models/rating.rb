class Rating < ApplicationRecord
  belongs_to :user
  belongs_to :sport

  enum :self_declared_level,
       { beginner: 0, intermediate: 1, advanced: 2, pro: 3 },
       prefix: :level

  validates :user_id, uniqueness: { scope: :sport_id }
  validates :mu, :rd, :volatility, :matches_played, presence: true

  # Confirmed matches before the number means anything. Until then Glicko-2 is
  # still guessing: a first win can move a new player by about 170 points,
  # and showing that as a settled rating is the number lying about itself.
  PROVISIONAL_AFTER = 5

  # Where a self-assessment starts you. It is a place to begin searching for
  # your level, never a rating — which is why it only ever sets mu and leaves
  # the deviation untouched.
  STARTING_MU = {
    "beginner"     => 1300.0,
    "intermediate" => 1500.0,
    "advanced"     => 1700.0,
    "pro"          => 1900.0
  }.freeze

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

  # Where the rating sits among the four onboarding answers. The starting
  # points (STARTING_MU) sit in the middle of each band, so a new player is in
  # the band they chose until results move them out of it.
  LEVEL_FLOORS = { "intermediate" => 1400.0, "advanced" => 1600.0, "pro" => 1800.0 }.freeze

  def level_band
    LEVEL_FLOORS.reverse_each { |level, floor| return level if mu >= floor }
    "beginner"
  end

  def self.level_index(level)
    self_declared_levels.fetch(level.to_s)
  end

  # Glicko-2 mu maps to the familiar 1500-scale that clients display.
  def display_score
    mu.round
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

  # A self-assessment may seed the rating only while it is still provisional;
  # once real results exist they, not an opinion, decide where you stand.
  def apply_self_declared_level!(level)
    key = level.to_s
    raise ArgumentError, "unknown level: #{key}" unless STARTING_MU.key?(key)
    return false unless provisional?

    update!(self_declared_level: key, mu: STARTING_MU.fetch(key))
    true
  end
end
