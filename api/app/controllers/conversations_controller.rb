class ConversationsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_conversation, only: [:show, :read, :accept, :decline]

  def index
    convos = current_user.conversations.includes(:user1, :user2, messages: :sender)
    convos = convos.where(status: params[:status]) if params[:status].present?
    render json: { conversations: convos.map { |c| serialize_conversation(c) } }
  end

  def show
    render json: { conversation: serialize_conversation(@conversation) }
  end

  # POST /conversations/with/:user_id
  # Find-or-create a conversation request between current_user and the target.
  def open
    target = User.find(params[:user_id])
    if target.id == current_user.id
      return render json: { error: I18n.t("errors.cant_chat_with_self", default: "Can't chat with yourself") }, status: :unprocessable_entity
    end
    unless Conversation.allowed_between?(current_user, target)
      return render json: { error: I18n.t("errors.chat_blocked", default: "Can't chat with this user") }, status: :forbidden
    end

    convo = Conversation.between(current_user, target)
    if convo.new_record?
      convo.requester_id = current_user.id
      convo.status = :requested
      convo.save!
      Notification.create_safely(target, :conversation_requested, {
        conversation_id: convo.id,
        actor_full_name: current_user.full_name || current_user.email,
      })
    end
    render json: { conversation: serialize_conversation(convo) }
  end

  # PATCH /conversations/:id/accept - recipient accepts a request.
  def accept
    return render_forbidden unless @conversation.recipient.id == current_user.id
    return render_invalid_state unless @conversation.status_requested?
    @conversation.update!(status: :accepted)
    Notification.create_safely(@conversation.requester, :conversation_accepted, {
      conversation_id: @conversation.id,
      actor_full_name: current_user.full_name || current_user.email,
    })
    render json: { conversation: serialize_conversation(@conversation) }
  end

  # PATCH /conversations/:id/decline - recipient declines.
  def decline
    return render_forbidden unless @conversation.recipient.id == current_user.id
    return render_invalid_state unless @conversation.status_requested?
    @conversation.update!(status: :declined)
    render json: { conversation: serialize_conversation(@conversation) }
  end

  # POST /conversations/:id/read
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
      status:          convo.status,
      requester_id:    convo.requester_id,
      last_message_at: convo.last_message_at,
      unread_count:    convo.unread_count_for(current_user),
      other_user:      PublicUserSerializer.new(convo.other_user(current_user)).serializable_hash,
      can_send:        convo.can_send_message?(current_user),
      last_message:    last && {
        id:         last.id,
        body:       last.body.length > 120 ? last.body[0, 120] + "…" : last.body,
        sender_id:  last.sender_id,
        created_at: last.created_at,
      },
    }
  end

  def render_forbidden
    render json: { error: I18n.t("errors.forbidden", default: "Forbidden") }, status: :forbidden
  end

  def render_invalid_state
    render json: { error: I18n.t("errors.invalid_state", default: "Invalid state for this action") }, status: :unprocessable_entity
  end
end
