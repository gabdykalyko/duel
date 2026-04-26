class MessagesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_conversation

  def index
    after_id = params[:after_id].presence&.to_i
    messages = @conversation.messages
    messages = messages.where("id > ?", after_id) if after_id
    render json: { messages: messages.map { |m| serialize_message(m) } }
  end

  def create
    unless @conversation.can_send_message?(current_user)
      return render json: { error: I18n.t("errors.cant_send_message", default: "Can't send a message in this conversation right now") }, status: :forbidden
    end

    msg = @conversation.messages.build(sender: current_user, body: params.dig(:message, :body))
    if msg.save
      render json: { message: serialize_message(msg) }, status: :created
    else
      render json: { errors: msg.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private

  def set_conversation
    @conversation = Conversation.involving(current_user).find(params[:conversation_id])
  end

  def serialize_message(m)
    {
      id:           m.id,
      body:         m.body,
      sender_id:    m.sender_id,
      read_at:      m.read_at,
      created_at:   m.created_at,
      is_mine:      m.sender_id == current_user.id,
    }
  end
end
