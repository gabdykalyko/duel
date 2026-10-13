# The page behind a shared link: Open Graph tags for WhatsApp and Telegram to
# unfurl, the picture, and one button into the app. Used by every share card.
module SharePage
  extend ActiveSupport::Concern

  private

  # `card` answers title, description, locale; `url` is the share link; the
  # picture is at "#{url}/card.png".
  def render_share_page(card:, url:, cta_url:)
    render html: share_page_html(card, url, cta_url).html_safe, content_type: "text/html"
  end

  def render_share_image(card)
    expires_in 1.hour, public: true
    send_data card.png, type: "image/png", disposition: "inline"
  end

  # The app, opened on the sharer's public card, in the sharer's language.
  def share_join_url(user, locale)
    base = ENV.fetch("WEB_APP_URL", "http://localhost:5180").chomp("/")
    "#{base}/i/#{user.invite_token}?lng=#{locale}"
  end

  def share_page_html(card, url, cta_url)
    h = ->(s) { ERB::Util.html_escape(s) }
    image = "#{url}/card.png"
    <<~HTML
      <!doctype html>
      <html lang="#{card.locale}">
      <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>#{h.(card.title)}</title>
        <meta name="description" content="#{h.(card.description)}">
        <meta property="og:type" content="website">
        <meta property="og:site_name" content="Duel">
        <meta property="og:title" content="#{h.(card.title)}">
        <meta property="og:description" content="#{h.(card.description)}">
        <meta property="og:url" content="#{h.(url)}">
        <meta property="og:image" content="#{h.(image)}">
        <meta property="og:image:width" content="#{MatchCard::WIDTH}">
        <meta property="og:image:height" content="#{MatchCard::HEIGHT}">
        <meta name="twitter:card" content="summary_large_image">
        <style>
          body { margin: 0; font-family: system-ui, sans-serif; background: #faf5ff; color: #18181b; }
          main { max-width: 640px; margin: 0 auto; padding: 24px 16px; text-align: center; }
          img { width: 100%; height: auto; border-radius: 12px; }
          a.cta { display: inline-block; margin-top: 20px; padding: 14px 24px; background: #7c3aed; color: #fff;
                  border-radius: 10px; text-decoration: none; font-weight: 600; }
        </style>
      </head>
      <body>
        <main>
          <img src="#{h.(image)}" alt="#{h.(card.title)}" width="#{MatchCard::WIDTH}" height="#{MatchCard::HEIGHT}">
          <p>#{h.(card.description)}</p>
          <a class="cta" href="#{h.(cta_url)}">#{h.(I18n.t('share.cta', locale: card.locale))}</a>
        </main>
      </body>
      </html>
    HTML
  end
end
