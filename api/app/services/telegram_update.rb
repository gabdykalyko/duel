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
        text: ask_text(login, device),
        reply_markup: { inline_keyboard: buttons(login) }
      )
    end
  end

  def ask_text(login, device)
    return I18n.t("telegram.bot.ask_login_code", device: device) if login.match_code

    "#{I18n.t('telegram.bot.ask_login', device: device)}\n\n#{I18n.t('telegram.bot.no_code_note')}"
  end

  # With a code: the right one among two others, in a random order.
  def buttons(login)
    not_me = { text: I18n.t("telegram.bot.not_me"), callback_data: "no:#{login.token}" }
    return [ [ { text: I18n.t("telegram.bot.confirm"), callback_data: "ok:#{login.token}" }, not_me ] ] unless login.match_code

    [ login.code_choices.map { |code| { text: code, callback_data: "ok:#{login.token}:#{code}" } }, [ not_me ] ]
  end

  def on_button(callback)
    verb, token, code = callback["data"].to_s.split(":", 3)
    return sign_out_everywhere(callback, token) if verb == "out"

    login = TelegramLogin.find_by(token: token)
    return if login.nil? || !%w[ok no].include?(verb)

    outcome = verb == "ok" ? login.confirm_with!(callback["from"], code) : login.reject!
    # :expired also means "answered already": Telegram delivers a press again,
    # and that must not replace what the message says.
    outcome = earlier_answer(login.reload, verb, code, callback["from"]) || outcome if outcome == :expired
    text = I18n.t(
      { confirmed: "signed_in", rejected: "rejected", suspended: "suspended", expired: "link_expired", wrong_code: "wrong_code" }.fetch(outcome),
      scope: "telegram.bot", locale: login.locale
    )
    # Under a confirmed sign-in, a way out for somebody who confirmed a link
    # another person sent them: it ends every session the account has.
    markup = if outcome == :confirmed
      { inline_keyboard: [ [ { text: I18n.t("telegram.bot.sign_out_everywhere", locale: login.locale),
                               callback_data: "out:#{login.user_id}" } ] ] }
    end

    answer(callback, text, reply_markup: markup)
  end

  # What this very press was answered with before, if it was.
  def earlier_answer(login, verb, code, from)
    return (:rejected if login.status_rejected?) if verb == "no"

    right = !login.match_code || login.code_matches?(code)
    return (:wrong_code unless right) if login.status_rejected?
    return unless right && login.user&.telegram_id == from["id"]
    return :suspended if login.status_suspended?

    :confirmed if login.status_confirmed? || login.status_used?
  end

  # "It was not me — sign out everywhere". Only the Telegram the account is
  # can press it for that account.
  def sign_out_everywhere(callback, user_id)
    user = User.active.find_by(id: user_id.to_i, telegram_id: callback.dig("from", "id"))
    return if user.nil?

    user.revoke_sessions!
    answer(callback, I18n.t("telegram.bot.signed_out_everywhere", locale: user.locale))
  end

  def answer(callback, text, reply_markup: nil)
    TelegramBot.call("answerCallbackQuery", callback_query_id: callback["id"])
    TelegramBot.call("editMessageText", { chat_id: callback.dig("message", "chat", "id"),
                                          message_id: callback.dig("message", "message_id"), text: text,
                                          reply_markup: reply_markup }.compact)
  rescue TelegramBot::Failed => e
    # A press delivered again writes the same words; Telegram calls that an error.
    raise unless e.message.include?("message is not modified")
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
