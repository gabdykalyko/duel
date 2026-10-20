# NTRP (USTA's National Tennis Rating Program): the level scale amateur tennis
# in Almaty already speaks — tournaments are "up to 3.0 NTRP", "up to 3.5".
# Duel's rating is Glicko-2 underneath, but players only ever see it on the
# NTRP scale, with two decimals (as DUPR and UTR do): 1586 points read "3.78",
# so the whole part is the NTRP step and the decimals say where in it. NTRP
# also appears as:
#
# - a level a player names before they have results (onboarding, while the
#   rating is provisional), which seeds where the rating starts; and
# - a half step, the band a rating falls in (`for_mu`), for level ranges and
#   filters.
#
# Each half step is a band of STEP points with 3.5 starting at BASE, so a new
# player who skips onboarding (1500) reads as 3.5 — a typical club amateur.
# The mapping is a starting guess, to be calibrated against coaches' own NTRP
# for their players once the first leagues run (docs/decisions.md).
module Ntrp
  LEVELS = %w[2.0 2.5 3.0 3.5 4.0 4.5 5.0 5.5].freeze
  STEP = 150.0
  BASE = 1500.0

  # Glicko-2 points per whole NTRP step.
  POINTS_PER_UNIT = STEP * 2

  def self.index(level) = LEVELS.index(level)

  # A rating on the NTRP scale, two decimals: 1500 → 3.5, 1586 → 3.78.
  # Truncated, not rounded, so the number never shows a step its band has not
  # reached: 1499 points read 3.49 and filter as 3.0, not "3.50" and 3.0.
  def self.scale(mu) = ((3.5 + (mu - BASE) / POINTS_PER_UNIT) * 100).floor / 100.0

  # A change in points (a match, a year, a gap) on the same scale: +12 → +0.04.
  def self.scale_delta(points) = (points / POINTS_PER_UNIT).round(2)

  # "+0.04", "−0.08" (a real minus sign), for text.
  def self.signed(delta) = delta.negative? ? "−#{format('%.2f', delta.abs)}" : "+#{format('%.2f', delta)}"

  # Where a level's band starts (2.0 has no floor: everything below 2.5).
  def self.floor(level)
    BASE + (index(level) - index("3.5")) * STEP
  end

  def self.for_mu(mu)
    LEVELS.reverse.find { |l| l == LEVELS.first || mu >= floor(l) }
  end

  # The middle of the band, so a self-declared player sits in the level they
  # chose until results move them.
  def self.starting_mu(level) = floor(level) + STEP / 2

  # The mu range of a level, for filtering: open below 2.0 and above 5.5.
  def self.mu_range(level)
    i = index(level)
    low  = i.zero? ? -Float::INFINITY : floor(level)
    high = i == LEVELS.size - 1 ? Float::INFINITY : floor(LEVELS[i + 1])
    low...high
  end

  # "3.5", 3.5, "3,5" and 35 (as stored) all mean 3.5; anything else is nil.
  def self.normalize(value)
    return nil if value.blank?

    number = value.is_a?(Integer) && value >= 10 ? value / 10.0 : Float(value.to_s.tr(",", "."), exception: false)
    return nil unless number

    level = format("%.1f", number)
    LEVELS.include?(level) ? level : nil
  end

  # Stored as tenths in an integer column (35), read and written as "3.5".
  class Type < ActiveModel::Type::Value
    def type = :ntrp

    def cast(value)
      return nil if value.nil?

      Ntrp.normalize(value) || value.to_s
    end

    def serialize(value)
      level = Ntrp.normalize(value)
      level && (level.to_f * 10).round
    end

    def deserialize(value)
      value.nil? ? nil : format("%.1f", value.to_i / 10.0)
    end
  end
end
