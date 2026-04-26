class Challenge < ApplicationRecord
  belongs_to :challenger, class_name: "User"
  belongs_to :opponent,   class_name: "User"
  belongs_to :sport
  has_one :match, dependent: :nullify

  enum :status, {
    pending:   0,
    accepted:  1,
    declined:  2,
    cancelled: 3,
    played:    4,
    expired:   5
  }, prefix: true

  validates :proposed_at, presence: true
  validate :different_users

  scope :involving, ->(user) {
    where("challenger_id = :id OR opponent_id = :id", id: user.id)
  }

  def opponent_for(user)
    user.id == challenger_id ? opponent : challenger
  end

  private

  def different_users
    errors.add(:opponent, :must_differ_from_challenger) if challenger_id == opponent_id
  end
end
