class Message < ApplicationRecord
  belongs_to :conversation
  belongs_to :sender, class_name: "User"

  validates :body, presence: true, length: { maximum: 5000 }
  validate :sender_is_participant

  after_create_commit :touch_conversation

  private

  def sender_is_participant
    return if conversation && [ conversation.user1_id, conversation.user2_id ].include?(sender_id)
    errors.add(:sender, :must_be_a_participant)
  end

  def touch_conversation
    conversation.update_column(:last_message_at, created_at)
  end
end
