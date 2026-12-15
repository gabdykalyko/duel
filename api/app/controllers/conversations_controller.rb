class ConversationsController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :open, to: 20, within: 1.hour
  before_action :set_conversation, only: [ :show, :read ]

  def index
    inbox = Inbox.new(current_user, status: params[:status])
    @support_contact_id = inbox.support_id
    render json: {
      conversations: inbox.rows.map { |row|
        serialize_conversation(row.conversation,
                               unread_count: row.unread,
                               last_message: row.last_message,
                               blocked_ids: inbox.blocked_ids,
                               has_messages: !row.last_message.nil?)
      }
    }
  end

  def show
    render json: { conversation: serialize_conversation(@conversation) }
  end

  # POST /conversations/with/:user_id — find or start the conversation
  # (Conversation.open_by, shared with the site).
  def open
    convo = Conversation.open_by(current_user, User.find(params[:user_id]))
    render json: { conversation: serialize_conversation(convo) }
  rescue ActionRefused => e
    render json: { error: e.message_for_people }, status: e.status
  end

  # POST /conversations/:id/read
  def read
    @conversation.mark_read_by(current_user)
    render json: { conversation: serialize_conversation(@conversation.reload) }
  end

  private

  def set_conversation
    @conversation = Conversation.involving(current_user).find(params[:id] || params[:conversation_id])
  end

  def serialize_conversation(convo, unread_count: nil, last_message: :unset, blocked_ids: nil, has_messages: nil)
    last = last_message == :unset ? convo.messages.last : last_message
    {
      id:              convo.id,
      status:          convo.status,
      requester_id:    convo.requester_id,
      last_message_at: convo.last_message_at,
      unread_count:    unread_count || convo.unread_count_for(current_user),
      other_user:      PublicUserSerializer.new(convo.other_user(current_user)).serializable_hash,
      # The other end is the developer: clients label it so.
      support:         convo.other_user(current_user).id == support_contact_id,
      can_send:        convo.can_send_message?(current_user, blocked_ids: blocked_ids, has_messages: has_messages),
      last_message:    last && {
        id:         last.id,
        body:       last.body.length > 120 ? last.body[0, 120] + "…" : last.body,
        sender_id:  last.sender_id,
        created_at: last.created_at
      }
    }
  end

  def support_contact_id
    return @support_contact_id if defined?(@support_contact_id)

    @support_contact_id = User.support_contact&.id
  end
end
