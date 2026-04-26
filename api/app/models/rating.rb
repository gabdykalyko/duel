class Rating < ApplicationRecord
  belongs_to :user
  belongs_to :sport

  enum :self_declared_level,
       { beginner: 0, intermediate: 1, advanced: 2, pro: 3 },
       prefix: :level

  validates :user_id, uniqueness: { scope: :sport_id }
  validates :mu, :rd, :volatility, :matches_played, presence: true

  # Glicko-2 mu maps to the familiar 1500-scale that clients display.
  def display_score
    mu.round
  end
end
