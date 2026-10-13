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

  def create
    contact = User.support_contact
    if contact.nil? || contact.id == current_user.id
      return render json: { error: I18n.t("support.unavailable") }, status: :unprocessable_entity
    end
    # A block works here as everywhere: the developer can stop an abusive
    # player, and a player who blocked the developer is not pulled back in.
    unless Conversation.allowed_between?(current_user, contact)
      return render json: { error: I18n.t("errors.chat_blocked", default: "Can't chat with this user") }, status: :forbidden
    end

    convo = Conversation.between(current_user, contact)
    Conversation.transaction do
      if convo.new_record?
        convo.requester_id = current_user.id
        convo.status = :accepted
        convo.save!
        Message.create!(conversation: convo, sender: contact,
                        body: I18n.t("support.greeting", locale: current_user.locale))
      elsif !convo.status_accepted?
        convo.update!(status: :accepted)
      end
    end

    render json: { conversation: { id: convo.id } }
  end
end
