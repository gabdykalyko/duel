# The page behind a shared link: Open Graph tags for WhatsApp and Telegram to
# unfurl, the picture, and one button to the sharer's public card. Used by
# every share card; the page is one of the public pages (PublicController),
# in the sharer's language.
module SharePage
  extend ActiveSupport::Concern

  private

  # `card` answers title, description, locale; `url` is the share link; the
  # picture is at "#{url}/card.png".
  def render_share_page(card:, url:, user:)
    @personal = true
    @card = card
    @share_url = url
    I18n.with_locale(card.locale.to_s == "kk" ? :kk : :ru) do
      @cta_url = public_invite_path(user.invite_token)
      render "pages/share"
    end
  end

  def render_share_image(card)
    expires_in 1.hour, public: true
    send_data card.png, type: "image/png", disposition: "inline"
  end
end
