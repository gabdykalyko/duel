module Site
  # Chat (the app's (tabs)/chat.tsx and chat/[id].tsx): the inbox, a
  # conversation, writing, and starting one from a player's card. The rules
  # are Conversation's (.open_by, #post_by, #can_send_message?), as for the
  # API's /conversations. A new message refreshes both players' pages over
  # the socket (Message#refresh_pages); the page also polls while the socket
  # is not connected, because tunnels and proxies eat WebSockets.
  class ChatsController < SiteController
    limit_per_player :message, to: 30, within: 1.minute
    limit_per_player :message, to: 500, within: 1.day
    limit_per_player :open, to: 20, within: 1.hour

    def index
      @section = :chats
      @inbox = Inbox.new(current_player)
    end

    def show
      @section = :chats
      @conversation = Conversation.involving(current_player).find(params[:id])
      @conversation.mark_read_by(current_player)
      @inbox = Inbox.new(current_player)
      @row = @inbox.rows.find { |r| r.conversation.id == @conversation.id }
      @messages = @conversation.recent_messages
    end

    def message
      conversation = Conversation.involving(current_player).find(params[:id])
      message = conversation.post_by(current_player, params[:body].to_s.strip)
      alert = message.errors.full_messages.to_sentence unless message.persisted?
      redirect_to site_chat_path(conversation), status: :see_other, flash: { alert: alert }.compact
    rescue ActionRefused => e
      redirect_to site_chat_path(conversation), status: :see_other, alert: e.message_for_people
    end

    # «Написать» on a player's card.
    def open
      conversation = Conversation.open_by(current_player, User.find(params[:id]))
      redirect_to site_chat_path(conversation), status: :see_other
    rescue ActionRefused => e
      back_with(alert: e.message_for_people, fallback: site_player_path(params[:id]))
    end
  end
end
