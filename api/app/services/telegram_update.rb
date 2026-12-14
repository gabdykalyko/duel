# One update from the bot's webhook (TelegramWebhookController).
#
# `/start login_<token>` asks the person to confirm a sign-in with two buttons;
# the buttons confirm or reject it (TelegramLogin#confirm_with! / #reject!).
# Anything else gets a short hello. The bot never reads what people write
# beyond that. Answers in the language the sign-in was started in.
class TelegramUpdate
  START = %r{\A/start login_(?<token>[A-Za-z0-9_-]{32})\z}

  def initialize(update)
    @update = update
  end

  def call
    if (message = @update["message"])
      on_message(message)
    elsif (callback = @update["callback_query"])
      on_button(callback)
    end
  end

  private

  def on_message(message)
    return unless message.dig("chat", "type") == "private"

    chat = message.dig("chat", "id")
    match = START.match(message["text"].to_s.strip)
    login = match && TelegramLogin.find_by(token: match[:token])

    if login&.open?
      ask(chat, login)
    elsif match
      say(chat, I18n.t("telegram.bot.link_expired", locale: locale_of(message["from"])))
    else
      say(chat, I18n.t("telegram.bot.hello", site: site_url, locale: locale_of(message["from"])))
    end
  end

  def ask(chat, login)
    I18n.with_locale(login.locale) do
      device = login.client_info.present? ? I18n.t("telegram.bot.device", device: login.client_info) : ""
      TelegramBot.send_message(
        chat_id: chat,
        text: I18n.t("telegram.bot.ask_login", device: device),
        reply_markup: { inline_keyboard: [ [
          { text: I18n.t("telegram.bot.confirm"), callback_data: "ok:#{login.token}" },
          { text: I18n.t("telegram.bot.not_me"), callback_data: "no:#{login.token}" }
        ] ] }
      )
    end
  end

  def on_button(callback)
    verb, token = callback["data"].to_s.split(":", 2)
    login = TelegramLogin.find_by(token: token)
    return if login.nil? || !%w[ok no].include?(verb)

    outcome = verb == "ok" ? login.confirm_with!(callback["from"]) : login.reject!
    text = I18n.t(
      { confirmed: "signed_in", rejected: "rejected", suspended: "suspended", expired: "link_expired" }.fetch(outcome),
      scope: "telegram.bot", locale: login.locale
    )

    TelegramBot.call("answerCallbackQuery", callback_query_id: callback["id"])
    TelegramBot.call("editMessageText", chat_id: callback.dig("message", "chat", "id"),
                                        message_id: callback.dig("message", "message_id"), text: text)
  end

  def say(chat, text)
    TelegramBot.send_message(chat_id: chat, text: text)
  end

  # Telegram tells us the app's language; Duel speaks three.
  def locale_of(from)
    code = from.to_h["language_code"].to_s[0, 2]
    User::AVAILABLE_LOCALES.include?(code) ? code : "ru"
  end

  def site_url
    ENV.fetch("WEB_APP_URL", "https://duel.hokage.dev")
  end
end
