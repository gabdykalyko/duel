# "Войти через Telegram" — the only way in, on the site and in the app, and
# the same flow as dentistry and mybudget (docs/decisions.md, "One sign-in for
# every project: the Telegram bot").
#
# 1. The client makes a token and a secret (or lets us make them) and opens
#    t.me/<bot>?start=login_<token>.
# 2. The bot asks the person to confirm and shows the device (TelegramUpdate).
# 3. The client polls with its secret; the first poll after the confirmation
#    gets the JWT, once. A new Telegram becomes a new account.
#
# Signing in and signing up are still the same act. POST /auth/telegram/poll is
# the JWT dispatch request (config/initializers/devise.rb).
class TelegramLoginsController < ApplicationController
  before_action :authenticate_user!, only: :destroy

  # GET /auth/telegram — whether the button can work, and where it leads, so
  # the site can open the link inside the click (a popup blocker allows that,
  # not one after a round trip).
  def show
    prefix = link_prefix
    render json: { enabled: prefix.present?, bot: TelegramBot.username, link_prefix: prefix }
  end

  # POST /auth/telegram { token?, secret?, device?, accept_terms }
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
                                 client_info: params[:device].presence || device_summary)
    render json: {
      url: "#{prefix}#{login.token}",
      token: login.token,
      secret: (secret if made_here),
      expires_in: TelegramLogin::TTL.to_i
    }, status: :created
  rescue ActiveRecord::RecordInvalid, ArgumentError
    render_bad_request
  end

  # POST /auth/telegram/poll { token, secret }
  #
  # pending → 200; confirmed → 200 with the user and the JWT in Authorization,
  # once; rejected / expired / unknown / wrong secret → 410; the account is
  # suspended → 403. A wrong secret looks exactly like an unknown token.
  def poll
    login = TelegramLogin.find_by(token: params[:token].to_s)
    return render_status("expired", :gone) unless login&.secret_matches?(params[:secret].to_s)

    if login.status_suspended? || (login.status_confirmed? && login.user.gone?)
      return render json: { status: "suspended", error: I18n.t("auth.suspended") }, status: :forbidden
    end
    return signed_in(login) if login.status_confirmed? && login.claim!
    return render_status("rejected", :gone) if login.status_rejected?
    return render_status("expired", :gone) unless login.open?

    render_status("pending", :ok)
  end

  # DELETE /logout — warden-jwt_auth has already denylisted the token by now.
  def destroy
    render json: { message: I18n.t("auth.logged_out", default: "Logged out") }
  end

  private

  def signed_in(login)
    user = login.user
    user.update!(Legal.current?(user) ? {} : { terms_accepted_at: Time.current, terms_version: Legal::VERSION })

    sign_in(user, store: false)
    render json: {
      status: "confirmed",
      user: UserSerializer.new(user).serializable_hash,
      # A brand new account has nothing on it yet; the client sends them into
      # onboarding, where the level is asked and the name can be corrected.
      new_user: login.created_user
    }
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
