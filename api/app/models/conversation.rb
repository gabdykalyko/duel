class Conversation < ApplicationRecord
  belongs_to :user1, class_name: "User"
  belongs_to :user2, class_name: "User"
  belongs_to :requester, class_name: "User"
  has_many :messages, -> { order(created_at: :asc) }, dependent: :destroy

  enum :status, { requested: 0, accepted: 1, declined: 2 }, prefix: true

  validates :user1_id, uniqueness: { scope: :user2_id }
  validate :users_differ
  validate :user_pair_ordered
  validate :requester_is_a_participant

  scope :involving, ->(user) {
    where("user1_id = :id OR user2_id = :id", id: user.id).order(last_message_at: :desc)
  }

  # Always store with the smaller id in user1_id so the (user1, user2) pair
  # is unique no matter who initiates.
  def self.between(a, b)
    return nil if a.id == b.id
    a_id, b_id = [ a.id, b.id ].minmax
    find_or_initialize_by(user1_id: a_id, user2_id: b_id)
  end

  # Anyone can request a chat with anyone — except blocked pairs.
  def self.allowed_between?(a, b)
    !a.blocked?(b) && !a.blocked_by?(b)
  end

  def participant?(user)
    user.id == user1_id || user.id == user2_id
  end

  def other_user(user)
    user.id == user1_id ? user2 : user1
  end

  def recipient
    user1_id == requester_id ? user2 : user1
  end

  # `blocked_ids` lets a caller listing many conversations pass
  # `User#hidden_user_ids` once instead of paying two queries per row.
  def can_send_message?(user, blocked_ids: nil)
    return false unless participant?(user)

    other = other_user(user)
    blocked = blocked_ids ? blocked_ids.include?(other.id) : !self.class.allowed_between?(user, other)
    # A block has to shut down conversations that already exist, not just stop
    # new ones from being opened.
    return false if blocked

    return true if status_accepted?
    # Before acceptance: only the requester can send the opening message.
    status_requested? && user.id == requester_id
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

  def requester_is_a_participant
    return unless requester_id
    return if [ user1_id, user2_id ].include?(requester_id)
    errors.add(:requester, :must_be_a_participant)
  end
end
