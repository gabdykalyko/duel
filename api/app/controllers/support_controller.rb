# "Write to the developer": a conversation with the person who makes Duel,
# opened at once and without the one-message limit a stranger gets — the point
# is that anyone can say what is wrong, as much as they need to. It opens with
# a greeting in the player's language, sent from the developer's account, so
# the first thing on the screen is a person rather than an empty box.
class SupportController < ApplicationController
  before_action :authenticate_user!

  # Whether there is somebody to write to, and who.
  def show
    contact = User.support_contact
    render json: {
      available: contact.present? && contact.id != current_user.id,
      contact:   contact && PublicUserSerializer.new(contact).serializable_hash
    }
  end

  # Conversation.open_support_for, shared with the site.
  def create
    convo = Conversation.open_support_for(current_user)
    render json: { conversation: { id: convo.id } }
  rescue ActionRefused => e
    render json: { error: e.message_for_people }, status: e.status
  end
end
