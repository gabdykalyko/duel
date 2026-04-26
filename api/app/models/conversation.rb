class Conversation < ApplicationRecord
  belongs_to :user1, class_name: "User"
  belongs_to :user2, class_name: "User"
  has_many :messages, -> { order(created_at: :asc) }, dependent: :destroy

  validates :user1_id, uniqueness: { scope: :user2_id }
  validate :users_differ
  validate :user_pair_ordered

  scope :involving, ->(user) {
    where("user1_id = :id OR user2_id = :id", id: user.id).order(last_message_at: :desc)
  }

  # Always store with the smaller id in user1_id so the (user1, user2) pair
  # is unique no matter who initiates.
  def self.between(a, b)
    return nil if a.id == b.id
    a_id, b_id = [a.id, b.id].minmax
    find_or_initialize_by(user1_id: a_id, user2_id: b_id)
  end

  # Chat is gated: at least one challenge must have existed between the two users.
  def self.allowed?(a, b)
    Challenge.where(challenger_id: [a.id, b.id], opponent_id: [a.id, b.id]).exists?
  end

  def participant?(user)
    user.id == user1_id || user.id == user2_id
  end

  def other_user(user)
    user.id == user1_id ? user2 : user1
  end

  def unread_count_for(user)
    messages.where(read_at: nil).where.not(sender_id: user.id).count
  end

  private

  def users_differ
    errors.add(:user2, :must_differ_from_user1) if user1_id == user2_id
  end

  def user_pair_ordered
    return unless user1_id && user2_id
    errors.add(:user1, :must_be_smaller_id) if user1_id > user2_id
  end
end
