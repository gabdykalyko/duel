# A player's place on a ladder. Position 1 is the top; positions stay
# contiguous — Ladder moves and closes the gaps, under its row lock.
class Ladder::Rung < ApplicationRecord
  self.table_name = "ladder_rungs"

  belongs_to :ladder
  belongs_to :user

  validates :user_id, uniqueness: { scope: :ladder_id }
  validates :position, numericality: { only_integer: true, greater_than: 0 }

  def away? = away_until.present? && away_until > Time.current
end
