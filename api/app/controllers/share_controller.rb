# The page behind a shared match link, and its picture. Public: WhatsApp and
# Telegram fetch both without an account to build the preview. Nothing here
# answers for a link nobody made, and a voided match or a sharer who is gone
# takes the card down.
class ShareController < ApplicationController
  before_action :set_share

  def show
    card = MatchCard.new(@share)
    render html: page(card).html_safe, content_type: "text/html"
  end

  def image
    expires_in 1.hour, public: true
    send_data MatchCard.new(@share).png, type: "image/png", disposition: "inline"
  end

  private

  def set_share
    @share = MatchShare.includes(:user, match: [ :player1, :player2, :sport, :challenge ]).find_by(token: params[:token])
    head :not_found unless @share&.visible?
  end

  # A link that opens the app on the sharer's own public card: the one place a
  # stranger can see who this is and sign up.
  def join_url
    base = ENV.fetch("WEB_APP_URL", "http://localhost:5180").chomp("/")
    "#{base}/i/#{@share.user.invite_token}?lng=#{MatchCard.new(@share).locale}"
  end

  def page(card)
    h = ->(s) { ERB::Util.html_escape(s) }
    image = "#{@share.url}/card.png"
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
        <meta property="og:url" content="#{h.(@share.url)}">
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
          <a class="cta" href="#{h.(join_url)}">#{h.(I18n.t('share.cta', locale: card.locale))}</a>
        </main>
      </body>
      </html>
    HTML
  end
end
