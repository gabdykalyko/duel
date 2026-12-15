class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :sender, class_name: "User"

  validates :body, presence: true, length: { maximum: 5000 }
  validate :sender_is_participant

  after_create_commit :touch_conversation
  after_create_commit :accept_on_answer
  # After the other two: accept_on_answer may change the conversation's status,
  # and a subscriber that has just been let in should hear about that message.
  after_create_commit :broadcast_to_participants
  # The site's pages hear it as a Turbo refresh: each reader's page morphs
  # itself, so whose message it is is decided per reader, as on the phone.
  after_create_commit :refresh_pages

  # The one shape a message takes on the wire. Whether it is *mine* is the
  # reader's business, not the message's, so REST adds it per request and the
  # socket leaves it to the client — one broadcast reaches both people.
  def chat_payload
    {
      id:         id,
      body:       body,
      sender_id:  sender_id,
      read_at:    read_at,
      created_at: created_at
    }
  end

  private

  def broadcast_to_participants
    ConversationChannel.broadcast_to(conversation, message: chat_payload)
  end

  def refresh_pages
    broadcast_refresh_to(conversation)
    [ conversation.user1_id, conversation.user2_id ].each { |id| broadcast_refresh_to(:inbox, id) }
  end

  def sender_is_participant
    return if conversation && [ conversation.user1_id, conversation.user2_id ].include?(sender_id)
    errors.add(:sender, :must_be_a_participant)
  end

  # Answering is accepting. There is no button for it because there does not
  # need to be one.
  def accept_on_answer
    return unless conversation.status_requested?
    return if sender_id == conversation.requester_id

    conversation.update_column(:status, Conversation.statuses[:accepted])
  end

  def touch_conversation
    conversation.update_column(:last_message_at, created_at)
  end
end
