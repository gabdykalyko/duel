class MessagesController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :create, to: 30, within: 1.minute
  limit_per_player :create, to: 500, within: 1.day
  before_action :set_conversation

  def index
    after_id = params[:after_id].presence&.to_i
    messages = if after_id
      @conversation.messages.where("id > ?", after_id).reorder(:id).limit(Conversation::HISTORY)
    else
      @conversation.recent_messages
    end
    render json: { messages: messages.map { |m| serialize_message(m) } }
  end

  # Conversation#post_by, shared with the site.
  def create
    msg = @conversation.post_by(current_user, params.dig(:message, :body))
    if msg.persisted?
      render json: { message: serialize_message(msg) }, status: :created
    else
      render json: { errors: msg.errors.full_messages }, status: :unprocessable_entity
    end
  rescue ActionRefused => e
    render json: { error: e.message_for_people }, status: e.status
  end

  private

  def set_conversation
    @conversation = Conversation.involving(current_user).find(params[:conversation_id])
  end

  def serialize_message(m)
    m.chat_payload.merge(is_mine: m.sender_id == current_user.id)
  end
end
