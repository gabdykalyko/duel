class ApplicationController < ActionController::API
  # Two ways to be signed in (docs/decisions.md, "The web build signs in with
  # a cookie, the phone with a token"): the phone app sends a Bearer JWT, the
  # web build carries the session cookie. A cookie rides along on its own, so
  # a request that carries a signed-in session proves it came from our page
  # with the session's CSRF token (X-CSRF-Token, from GET /auth/csrf) —
  # whatever else it carries: with a made-up "Authorization: Bearer x" next to
  # the cookie, Devise would still sign the request in by the cookie. The phone
  # app has no session, and a request with none acts as nobody (it gets its
  # 401), so neither needs one. The one anonymous request that creates a
  # session, the web build's sign-in, checks it itself.
  include ActionController::RequestForgeryProtection
  protect_from_forgery with: :exception, unless: :forgery_harmless?

  around_action :switch_locale

  rescue_from ActionController::InvalidAuthenticityToken do
    render json: { error: I18n.t("auth.csrf_failed"), code: "invalid_csrf" }, status: :unprocessable_entity
  end

  private

  def bearer_request?
    request.authorization.to_s.match?(/\ABearer\s+\S/i)
  end

  def forgery_harmless?
    !warden.authenticated?(:user)
  end

  def switch_locale(&action)
    I18n.with_locale(resolved_locale, &action)
  end

  def resolved_locale
    locale_from_param ||
      locale_from_user ||
      locale_from_header ||
      I18n.default_locale
  end

  def locale_from_param
    return unless params[:locale].present?
    sym = params[:locale].to_sym
    sym if I18n.available_locales.include?(sym)
  end

  def locale_from_user
    current_user.locale.to_sym if user_signed_in? && current_user.locale.present?
  rescue NoMethodError
    # current_user / user_signed_in? not available in this controller context
    nil
  end

  def locale_from_header
    accept = request.headers["Accept-Language"]
    return unless accept.present?
    requested = accept.scan(/[a-zA-Z]{2}/).first&.downcase&.to_sym
    requested if requested && I18n.available_locales.include?(requested)
  end
end
