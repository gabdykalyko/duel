class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :sender, class_name: "User"

  validates :body, presence: true, length: { maximum: 5000 }
  validate :sender_is_participant

  after_create_commit :touch_conversation
  after_create_commit :accept_on_answer

  private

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
