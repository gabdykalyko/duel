# The site after sign-in (ADR 0002 in hokage-ops, docs/decisions.md "The whole
# site is Rails, the app is iOS and Android"): server-rendered pages with Turbo,
# signed in by the Rails session cookie that the sign-in page's poll sets
# (TelegramLoginsController#session_poll). Never by a Bearer token: that is
# the phone app's, and a browser never sends one by itself.
#
# Every rule stays in the models and services the API calls; a page only shows
# their answers, and a form posts to an action that calls the same ones.
#
# Pages are closed to search engines (noindex) and in the player's language:
# their profile's once signed in, /kk or Accept-Language before.
class SiteController < ActionController::Base
  LOCALES = %w[ru kk en].freeze

  include PerPlayerLimits

  layout "site"
  protect_from_forgery with: :exception

  around_action :switch_locale
  before_action :require_player
  before_action :require_current_terms
  before_action :require_onboarding
  after_action :keep_out_of_search

  helper_method :current_player, :api_base, :unread_counts

  private

  # The signed-in player, from the session cookie only: warden.user reads the
  # session and runs no strategy, so a Bearer token (devise-jwt's) is never a
  # site session. A suspended or deleted account is signed out on the way
  # (Devise's hook on User#active_for_authentication?).
  def current_player
    return @current_player if defined?(@current_player)

    @current_player = warden.user(:user)
  end

  def require_player
    return if current_player

    redirect_to site_login_path(next: (request.fullpath if request.get? || request.head?), locale: (:kk if I18n.locale == :kk))
  end

  # The terms changed since this player accepted them: nothing else until
  # they accept the new version (the app's TermsGate).
  def require_current_terms
    return if current_player.nil? || Legal.current?(current_player)

    redirect_to site_terms_path(next: (request.fullpath if request.get? || request.head?))
  end

  # Neither answered nor skipped: this player has no starting point at all.
  def require_onboarding
    return if current_player.nil? || current_player.onboarded_at.present?

    redirect_to site_onboarding_path
  end

  def switch_locale(&action)
    I18n.with_locale(page_locale, &action)
  end

  def page_locale
    return current_player.locale if current_player && LOCALES.include?(current_player.locale)
    # ?lng=kk: what the app's web build read, kept by its old addresses' redirects.
    return "kk" if params[:locale] == "kk" || params[:lng] == "kk"

    requested = request.headers["Accept-Language"].to_s.scan(/[a-zA-Z]{2}/).first&.downcase
    LOCALES.include?(requested) ? requested : "ru"
  end

  def keep_out_of_search
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
  end

  # PerPlayerLimits: the same limits as the API's, counted per player, with
  # a page to go back to instead of a JSON error.
  def limited_player_id = current_player.id

  def too_many_requests
    redirect_back_or_to SiteNav.home, alert: t("errors.slow_down"), status: :see_other
  end

  def tennis = @tennis ||= Sport.find_by!(slug: "tennis")

  # Back to where the form was, with the model's answer on top.
  def back_with(alert: nil, notice: nil, fallback: SiteNav.home)
    flash[:alert] = alert if alert
    flash[:notice] = notice if notice
    redirect_back_or_to fallback, status: :see_other
  end

  # Where the site's scripts reach the API: /api on the same origin, in every
  # environment (ApiPrefix), so the session cookie goes with them.
  def api_base = ApiPrefix::PREFIX

  # Only a path on this site: never somebody else's address in ?next=.
  def safe_next(path, fallback)
    path = path.to_s
    path.start_with?("/") && !path.start_with?("//") && !path.include?("\\") ? path : fallback
  end

  # The numbers on the menu: unread chats and unread notifications.
  def unread_counts
    @unread_counts ||= {
      chats: Message.where(conversation_id: Conversation.where("user1_id = :id OR user2_id = :id", id: current_player.id).select(:id))
                    .where(read_at: nil).where.not(sender_id: current_player.id).count,
      notifications: current_player.notifications.unread.count
    }
  end
end
