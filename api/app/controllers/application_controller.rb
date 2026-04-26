class ApplicationController < ActionController::API
  around_action :switch_locale

  private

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
