# See CreateMatchFeedbacks.
class MatchFeedback < ApplicationRecord
  belongs_to :match
  belongs_to :user

  validates :again, inclusion: { in: [ true, false ] }
  validates :user_id, uniqueness: { scope: :match_id }
  validate :user_played_it

  private

  def user_played_it
    return if match.nil? || [ match.player1_id, match.player2_id ].include?(user_id)
    errors.add(:user, :must_be_a_player)
  end
end
