class Match < ApplicationRecord
  belongs_to :challenge, optional: true
  belongs_to :sport
  belongs_to :player1, class_name: "User"
  belongs_to :player2, class_name: "User"
  belongs_to :winner,  class_name: "User"
  belongs_to :reporter, class_name: "User"

  enum :status, { reported: 0, confirmed: 1, disputed: 2 }, prefix: true

  AUTO_CONFIRM_AFTER = 48.hours

  validates :played_at, :reported_at, :score_data, presence: true
  validate :winner_is_a_player
  validate :players_differ
  validate :reporter_is_a_player

  scope :involving, ->(user) {
    where("player1_id = :id OR player2_id = :id", id: user.id)
  }

  def loser
    winner_id == player1_id ? player2 : player1
  end

  def opponent_of(user)
    user.id == player1_id ? player2 : player1
  end

  def auto_confirm_at
    reported_at + AUTO_CONFIRM_AFTER
  end

  private

  def winner_is_a_player
    return if [ player1_id, player2_id ].include?(winner_id)
    errors.add(:winner, :must_be_a_player)
  end

  def players_differ
    errors.add(:player2, :must_differ_from_player1) if player1_id == player2_id
  end

  def reporter_is_a_player
    return if [ player1_id, player2_id ].include?(reporter_id)
    errors.add(:reporter, :must_be_a_player)
  end
end
