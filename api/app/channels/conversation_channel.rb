# Live messages for one conversation. Replaces the three-second poll every
# open chat screen used to run.
#
# Subscribing is authorised the same way GET /conversations/:id is: you have to
# be one of the two people in it. Nothing here re-checks whether you may
# *send* — that stays with Conversation#can_send_message? in the controller,
# because reading a conversation you are already in is always allowed.
class ConversationChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.involving(current_user).find_by(id: params[:id])
    return reject if conversation.nil?

    stream_for conversation
  end
end
