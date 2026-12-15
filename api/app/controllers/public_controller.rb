# The public pages: what people find by search or open from a link in
# WhatsApp or Telegram, without an account and without JavaScript
# (STANDARDS §8, docs/decisions.md "Public pages are Rails, the product is the
# app"). Russian at the bare path, Kazakh under /kk. An action on a page opens
# the app: the universal link to /app/... opens the installed app on a phone,
# and the web build of the app anywhere else.
#
# Not ApplicationController: that one is the JSON API (ActionController::API).
class PublicController < ActionController::Base
  LOCALES = %i[ru kk].freeze

  # A page that exists in both languages (/terms and /kk/terms). A shared
  # card is in its sharer's language only, and offers no switch.
  class_attribute :localized, default: true

  layout "public"
  around_action :switch_locale
  after_action :keep_out_of_search, unless: :indexable?

  helper_method :app_url, :alternate_locale_urls, :indexable?, :page_url

  private

  def switch_locale(&action)
    locale = params[:locale].presence_in(%w[kk]) || "ru"
    I18n.with_locale(locale, &action)
  end

  # Links on a Kazakh page stay Kazakh.
  def default_url_options
    I18n.locale == :kk ? { locale: :kk } : { locale: nil }
  end

  # The site after sign-in (ADR 0002): "/players/12" is the player's page
  # there, nothing is the rating. Signed out, the page asks to sign in first
  # and comes back. From a Kazakh page the site stays in Kazakh until the
  # player's profile says otherwise (SiteController#page_locale).
  def app_url(path = "")
    "#{path.presence || SiteNav.home}#{'?locale=kk' if I18n.locale == :kk}"
  end

  # The same page in the other language, for hreflang and the switcher.
  def alternate_locale_urls
    return {} unless localized

    LOCALES.index_with do |locale|
      url_for(request.path_parameters.merge(locale: locale == :ru ? nil : locale, only_path: false))
    end
  rescue ActionController::UrlGenerationError
    {}
  end

  def page_url
    request.original_url.split("?").first
  end

  # Search engines see only what the owner opened up (SEO_INDEXING=on, the
  # same switch as the sibling apps) and never a page about one person.
  def indexable?
    ENV["SEO_INDEXING"] == "on" && !@personal
  end

  def keep_out_of_search
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
  end
end
