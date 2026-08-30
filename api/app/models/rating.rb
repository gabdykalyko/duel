class Rating < ApplicationRecord
  belongs_to :user
  belongs_to :sport

  enum :self_declared_level,
       { beginner: 0, intermediate: 1, advanced: 2, pro: 3 },
       prefix: :level

  validates :user_id, uniqueness: { scope: :sport_id }
  validates :mu, :rd, :volatility, :matches_played, presence: true

  # Confirmed matches before the number means anything. Until then Glicko-2 is
  # still guessing: a first win can move a new player by more than 200 points,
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

  # How sure the system is, read straight off the rating deviation.
  def confidence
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
