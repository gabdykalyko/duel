# "Войти через Telegram" — the only way in, on the site and in the app, and
# the same flow as dentistry and mybudget (docs/decisions.md, "One sign-in for
# every project: the Telegram bot").
#
# 1. The client makes a token and a secret (or lets us make them) and opens
#    t.me/<bot>?start=login_<token>.
# 2. The bot asks the person to confirm and shows the device (TelegramUpdate).
# 3. The client polls with its secret; the first poll after the confirmation
#    signs in (and a repeat within a minute, for a lost answer). A new Telegram becomes a new account.
#
# Signing in and signing up are still the same act. The phone app polls
# POST /auth/telegram/poll, the JWT dispatch request (config/initializers/
# devise.rb), and keeps the token in expo-secure-store. The web build polls
# POST /auth/telegram/session and gets the httpOnly session cookie instead,
# so no token is ever handed to a script on the page (docs/decisions.md, "The
# web build signs in with a cookie, the phone with a token").
class TelegramLoginsController < ApplicationController
  before_action :authenticate_user!, only: :destroy

  # Starting a sign-in changes nothing anyone is signed in as, and the token
  # poll answers only the request that asked: the phone app, which has no
  # cookie and no CSRF token before it has signed in. The cookie poll sets a
  # session, so it always checks, signed in or not: a page elsewhere must not
  # be able to sign a visitor in as somebody else (login CSRF).
  skip_forgery_protection only: %i[create poll]
  before_action :verify_authenticity_token, only: :session_poll

  # GET /auth/telegram — whether the button can work, and where it leads, so
  # the site can open the link inside the click (a popup blocker allows that,
  # not one after a round trip).
  def show
    prefix = link_prefix
    render json: { enabled: prefix.present?, bot: TelegramBot.username, link_prefix: prefix }
  end

  # POST /auth/telegram { token?, secret?, device?, match_code?, accept_terms }
  #
  # A client that sends match_code gets `code` back, shows it, and the person
  # presses it in the bot (TelegramLogin#code). With TELEGRAM_CODE_REQUIRED=on
  # every sign-in is one of those.
  def create
    # Consent is asked of everybody at every sign-in, before anything else —
    # asking only new people would tell anyone who has an account.
    unless ActiveModel::Type::Boolean.new.cast(params[:accept_terms])
      return render json: { error: I18n.t("auth.terms_required") }, status: :unprocessable_entity
    end

    prefix = link_prefix
    return render json: { error: I18n.t("auth.telegram_unavailable") }, status: :service_unavailable if prefix.nil?

    token = params[:token].presence
    secret = params[:secret].presence
    return render_bad_request if token.nil? ^ secret.nil?

    # The app may have no secure random source handy; then both are made here
    # and the secret goes back to it once, over TLS.
    made_here = secret.nil?
    token ||= SecureRandom.alphanumeric(32)
    secret ||= SecureRandom.alphanumeric(43)

    login = TelegramLogin.start!(token: token.to_s, secret: secret.to_s, locale: I18n.locale,
                                 client_info: client_device,
                                 match_code: TelegramLogin.code_required? || ActiveModel::Type::Boolean.new.cast(params[:match_code]) || false)
    render json: {
      url: "#{prefix}#{login.token}",
      token: login.token,
      secret: (secret if made_here),
      expires_in: TelegramLogin::TTL.to_i
    }.merge(login.match_code ? { code: login.code } : {}), status: :created
  rescue ActiveRecord::RecordInvalid, ArgumentError
    render_bad_request
  end

  # POST /auth/telegram/poll { token, secret }
  #
  # pending → 200; confirmed → 200 with the user and the JWT in Authorization,
  # once and again for a minute after (the answer can be lost, REPEAT_WINDOW);
  # rejected / expired / unknown / wrong secret → 410; the account is
  # suspended → 403. A wrong secret looks exactly like an unknown token.
  def poll
    answer_poll(cookie: false)
  end

  # POST /auth/telegram/session { token, secret } with X-CSRF-Token
  #
  # The same answers as the poll, for the web build: on "confirmed" the
  # session cookie is set instead of a JWT, and the body carries the new
  # session's CSRF token (signing in replaces it).
  def session_poll
    answer_poll(cookie: true)
  end

  # GET /auth/csrf — the web build's CSRF token for this session. Starts a
  # session cookie if there was none; it holds no user until a sign-in.
  def csrf
    render json: { csrf_token: form_authenticity_token }
  end

  # DELETE /logout — for a token, warden-jwt_auth has already denylisted it by
  # now; a cookie session is ended here.
  def destroy
    unless bearer_request?
      sign_out(:user)
      reset_session
    end
    render json: { message: I18n.t("auth.logged_out", default: "Logged out") }
  end

  private

  def answer_poll(cookie:)
    login = TelegramLogin.find_by(token: params[:token].to_s)
    return render_status("expired", :gone) unless login&.secret_matches?(params[:secret].to_s)

    if login.status_suspended? || (login.status_confirmed? && login.user.gone?)
      return render json: { status: "suspended", error: I18n.t("auth.suspended") }, status: :forbidden
    end
    return signed_in(login, cookie: cookie) if login.status_confirmed? && login.claim!
    return signed_in(login, cookie: cookie) if login.reload.repeatable?
    return render_status("rejected", :gone) if login.status_rejected?
    return render_status("expired", :gone) unless login.open?

    render_status("pending", :ok)
  end

  def signed_in(login, cookie:)
    user = login.user
    user.update!(Legal.current?(user) ? {} : { terms_accepted_at: Time.current, terms_version: Legal::VERSION })

    body = {
      status: "confirmed",
      user: UserSerializer.new(user).serializable_hash,
      # A brand new account has nothing on it yet; the client sends them into
      # onboarding, where the level is asked and the name can be corrected.
      new_user: login.created_user
    }

    if cookie
      # A fresh session, so nothing a visitor carried in before signing in
      # (session fixation) survives into the signed-in one.
      reset_session
      sign_in(user)
      # When it began, for "sign out everywhere" (config/initializers/session_revocation.rb).
      warden.session(:user)["signed_in_at"] = Time.current.to_f
      render json: body.merge(csrf_token: form_authenticity_token)
    else
      sign_in(user, store: false)
      render json: body
    end
  end

  # Where a token goes to become a link: the bot, or in development without a
  # bot the stand-in page on this API. Nil when there is no way in.
  def link_prefix
    if (bot = TelegramBot.username)
      "https://t.me/#{bot}?start=login_"
    elsif TelegramBot.stand_in?
      "#{request.base_url}/dev/telegram/"
    end
  end

  # What the bot shows as the device. Whoever starts a sign-in writes it, and
  # somebody who sends another person their link would write "your iPhone" or
  # an instruction; so only the app's own labels are taken as sent, and
  # anything else is read from the User-Agent in a few known words.
  APP_DEVICES = [ "Duel, iPhone", "Duel, Android" ].freeze

  def client_device
    APP_DEVICES.include?(params[:device]) ? params[:device] : device_summary
  end

  # "Chrome на Windows": enough for the person to recognise their own press in
  # the bot, nothing that identifies them.
  def device_summary
    agent = request.user_agent.to_s
    browser = agent[/Edg|OPR|YaBrowser|Firefox|Chrome|Safari/]
    browser = { "Edg" => "Edge", "OPR" => "Opera", "YaBrowser" => "Яндекс Браузер" }.fetch(browser, browser)
    os = agent[/iPhone|iPad|Android|Windows|Mac OS X|Linux/]
    os = { "Mac OS X" => "macOS" }.fetch(os, os)
    [ browser, os ].compact.join(" · ").presence
  end

  def render_status(status, http_status)
    render json: { status: status }, status: http_status
  end

  def render_bad_request
    render json: { error: I18n.t("auth.bad_login_request") }, status: :unprocessable_entity
  end
end
