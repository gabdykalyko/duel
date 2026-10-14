# One game on one court. Finished, it points at the challenge and confirmed
# match it became; cancelled (somebody did not come), it counts for nobody.
class Arena::Game < ApplicationRecord
  self.table_name = "arena_games"

  belongs_to :arena
  belongs_to :player1, class_name: "User"
  belongs_to :player2, class_name: "User"
  belongs_to :winner, class_name: "User", optional: true
  belongs_to :challenge, optional: true

  enum :status, { playing: 0, finished: 1, cancelled: 2 }, prefix: true

  def involves?(user_id) = [ player1_id, player2_id ].include?(user_id)
  def opponent_id(user_id) = user_id == player1_id ? player2_id : player1_id
end
