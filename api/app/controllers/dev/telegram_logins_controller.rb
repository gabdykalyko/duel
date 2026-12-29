module Dev
  # Development without a bot token: this page stands in for the bot, so the
  # site and the app sign in locally with no Telegram at all. It goes through
  # the same TelegramLogin#confirm_with! / #reject! the bot's buttons do; only
  # the Telegram user is typed in (or an existing player picked) instead of
  # coming from Telegram.
  #
  # Routed in development only, and refuses even there once a real bot is
  # configured (TelegramBot.stand_in?).
  class TelegramLoginsController < ActionController::API
    before_action { head :not_found unless TelegramBot.stand_in? }

    # Players a developer can be, made to look as if they came from Telegram.
    FAKE_TELEGRAM_ID_BASE = 9_000_000_000

    # GET /dev/telegram/:token — what the bot's "/start login_…" would ask.
    def show
      login = TelegramLogin.find_by(token: params[:token])
      # The site opens this page inside the click and registers the token a
      # moment later; a real bot is never that fast. Look again for a while.
      if login.nil?
        return page("Duel · dev", "<p>Waiting for the sign-in to arrive…</p>", refresh: true)
      end
      return page("Duel · dev", "<p>This sign-in is over. Press “Sign in with Telegram” again.</p>") unless login.open?

      page("Duel · dev Telegram", form_html(login))
    end

    # POST /dev/telegram/:token — the buttons.
    def update
      login = TelegramLogin.find_by(token: params[:token])
      return page("Duel · dev", "<p>No such sign-in.</p>") if login.nil?

      outcome = params[:verb] == "no" ? login.reject! : login.confirm_with!(telegram_user, params[:code])
      page("Duel · dev", "<p><b>#{outcome}</b>. Go back to Duel: the site or the app signs in on its own.</p>")
    end

    private

    # An existing player, or a new Telegram user typed into the form.
    def telegram_user
      if (user = User.active.find_by(id: params[:user_id].presence))
        user.update!(telegram_id: FAKE_TELEGRAM_ID_BASE + user.id) if user.telegram_id.nil?
        return { "id" => user.telegram_id, "username" => user.telegram_username, "first_name" => user.first_name }
      end

      { "id" => params[:telegram_id].to_i.nonzero? || (FAKE_TELEGRAM_ID_BASE - SecureRandom.random_number(1_000_000)),
        "first_name" => params[:first_name], "last_name" => params[:last_name],
        "username" => params[:username].presence }
    end

    # As the bot's: the code the screen shows among two others, or one button.
    def confirm_buttons(login)
      return %(<button name="verb" value="ok">✅ Confirm</button>) unless login.match_code

      ([ login.code ] + login.decoy_codes).shuffle.map { |c| %(<button name="code" value="#{c}">#{c}</button>) }.join(" ")
    end

    def form_html(login)
      h = ->(s) { ERB::Util.html_escape(s) }
      players = User.active.order(updated_at: :desc).limit(30).map do |u|
        label = [ u.full_name || "##{u.id}", u.telegram_username && "@#{u.telegram_username}", u.phone ].compact.join(" · ")
        "<option value=\"#{u.id}\">#{h.(label)}</option>"
      end.join

      <<~HTML
        <p>This page stands in for the Telegram bot (no <code>TELEGRAM_BOT_TOKEN</code> in development).</p>
        <p>Sign in to Duel? Device: #{h.(login.client_info || '—')}</p>
        <form method="post">
          <fieldset><legend>An existing player</legend>
            <select name="user_id"><option value="">—</option>#{players}</select>
          </fieldset>
          <fieldset><legend>…or a Telegram user (new or known by id)</legend>
            <label>Telegram id <input name="telegram_id" inputmode="numeric" placeholder="random"></label><br>
            <label>First name <input name="first_name" value="Dev"></label><br>
            <label>Last name <input name="last_name" value="Player"></label><br>
            <label>Username <input name="username" placeholder="optional"></label>
          </fieldset>
          <p>
            #{confirm_buttons(login)}
            <button name="verb" value="no">❌ Not me</button>
          </p>
        </form>
      HTML
    end

    def page(title, body, refresh: false)
      render html: <<~HTML.html_safe, content_type: "text/html"
        <!doctype html>
        <html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
        #{'<meta http-equiv="refresh" content="1">' if refresh}
        <title>#{ERB::Util.html_escape(title)}</title>
        <style>body{font:16px system-ui;max-width:32rem;margin:2rem auto;padding:0 1rem}fieldset{margin:1rem 0}input,select,button{font:inherit;margin:.25rem 0}</style>
        </head><body>#{body}</body></html>
      HTML
    end
  end
end
