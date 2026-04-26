class ConversationsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_conversation, only: [:show, :read]

  def index
    convos = current_user.conversations.includes(:user1, :user2, messages: :sender)
    render json: { conversations: convos.map { |c| serialize_conversation(c) } }
  end

  def show
    render json: { conversation: serialize_conversation(@conversation) }
  end

  # POST /conversations/with/:user_id
  # Find-or-create a conversation between current_user and the target.
  def open
    target = User.find(params[:user_id])
    if target.id == current_user.id
      return render json: { error: I18n.t("errors.cant_chat_with_self", default: "Can't chat with yourself") }, status: :unprocessable_entity
    end
    unless Conversation.allowed?(current_user, target)
      return render json: { error: I18n.t("errors.chat_requires_challenge", default: "You can only chat with players you have a challenge with") }, status: :forbidden
    end

    convo = Conversation.between(current_user, target)
    convo.save! if convo.new_record?
    render json: { conversation: serialize_conversation(convo) }
  end

  # PATCH /conversations/:id/read - mark all unread messages from the other user as read.
  def read
    @conversation.messages.where(read_at: nil).where.not(sender_id: current_user.id).update_all(read_at: Time.current)
    render json: { conversation: serialize_conversation(@conversation.reload) }
  end

  private

  def set_conversation
    @conversation = Conversation.involving(current_user).find(params[:id] || params[:conversation_id])
  end

  def serialize_conversation(convo)
    last = convo.messages.last
    {
      id:              convo.id,
      last_message_at: convo.last_message_at,
      unread_count:    convo.unread_count_for(current_user),
      other_user:      PublicUserSerializer.new(convo.other_user(current_user)).serializable_hash,
      last_message:    last && {
        id:         last.id,
        body:       last.body.length > 120 ? last.body[0, 120] + "…" : last.body,
        sender_id:  last.sender_id,
        created_at: last.created_at,
      },
    }
  end
end
