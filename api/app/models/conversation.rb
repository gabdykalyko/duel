class Conversation < ApplicationRecord
  belongs_to :user1, class_name: "User"
  belongs_to :user2, class_name: "User"
  belongs_to :requester, class_name: "User"
  has_many :messages, -> { order(created_at: :asc) }, dependent: :destroy

  # No `declined`: answering is what accepts a conversation, and not answering
  # is what refuses it. Somebody you want gone is blocked, which closes the
  # conversation for both of you.
  enum :status, { requested: 0, accepted: 1 }, prefix: true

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
    !a.gone? && !b.gone? && !a.blocked?(b) && !a.blocked_by?(b)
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

  # `blocked_ids` and `has_messages` let a caller listing many conversations
  # answer once for all of them rather than paying a query per row.
  def can_send_message?(user, blocked_ids: nil, has_messages: nil)
    return false unless participant?(user)

    other = other_user(user)
    blocked = blocked_ids ? blocked_ids.include?(other.id) : !self.class.allowed_between?(user, other)
    # A block has to shut down conversations that already exist, not just stop
    # new ones from being opened.
    return false if blocked

    return true if status_accepted?
    # The person written to may always answer — answering is what accepts it.
    return true unless user.id == requester_id

    # Until they answer, whoever started it gets one message. That is the whole
    # of the protection: it costs no interface, and it is what stops the
    # leaderboard being used to bury somebody in messages they never wanted.
    has_messages.nil? ? messages.none? : !has_messages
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
