class Conversation < ApplicationRecord
  belongs_to :user1, class_name: "User"
  belongs_to :user2, class_name: "User"
  belongs_to :requester, class_name: "User"
  has_many :messages, -> { order(created_at: :asc) }, dependent: :destroy

  # How many messages a chat opens with, and the most one poll returns: the
  # whole history of a long chat in one answer was a page nobody needs.
  HISTORY = 200

  # The latest HISTORY messages, oldest first.
  def recent_messages(limit = HISTORY)
    messages.reorder(id: :desc).limit(limit).to_a.reverse
  end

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

  # Writing to somebody, from the API (POST /conversations/with/:user_id) or
  # a player's card on the site: the conversation between the two, started
  # as a request (and the other told) if there was none. Refused for oneself
  # and for a blocked pair.
  def self.open_by(requester, target)
    raise ActionRefused, :cant_chat_with_self if target.id == requester.id
    raise ActionRefused.new(:chat_blocked, status: :forbidden) unless allowed_between?(requester, target)

    convo = between(requester, target)
    return convo unless convo.new_record?

    convo.update!(requester_id: requester.id, status: :requested)
    Notification.create_safely(target, :conversation_requested, {
      conversation_id: convo.id,
      actor_full_name: requester.full_name || requester.email
    })
    convo
  end

  # "Write to the developer" (SupportController, the site's /me): a
  # conversation with the support contact, opened at once and without the
  # one-message limit a stranger gets, greeted in the player's language from
  # the developer's account. A block works here as everywhere.
  def self.open_support_for(user)
    contact = User.support_contact
    raise ActionRefused, :support_unavailable if contact.nil? || contact.id == user.id
    raise ActionRefused.new(:chat_blocked, status: :forbidden) unless allowed_between?(user, contact)

    convo = between(user, contact)
    transaction do
      if convo.new_record?
        convo.update!(requester_id: user.id, status: :accepted)
        Message.create!(conversation: convo, sender: contact,
                        body: I18n.t("support.greeting", locale: user.locale))
      elsif !convo.status_accepted?
        convo.update!(status: :accepted)
      end
    end
    convo
  end

  # A message from one of the two, returned unsaved with its errors; refused
  # while they may not write (Conversation#can_send_message?).
  def post_by(user, body)
    raise ActionRefused.new(:cant_send_message, status: :forbidden) unless can_send_message?(user)

    message = messages.build(sender: user, body: body)
    message.save
    message
  end

  def mark_read_by(user)
    messages.where(read_at: nil).where.not(sender_id: user.id).update_all(read_at: Time.current)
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
