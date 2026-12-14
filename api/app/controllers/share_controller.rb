# The page behind a shared match link, and its picture. Public: WhatsApp and
# Telegram fetch both without an account to build the preview. Nothing here
# answers for a link nobody made, and a voided match or a sharer who is gone
# takes the card down.
class ShareController < PublicController
  include SharePage
  self.localized = false
  before_action :set_share

  def show
    card = MatchCard.new(@share)
    render_share_page(card: card, url: @share.url, user: @share.user)
  end

  def image
    render_share_image(MatchCard.new(@share))
  end

  private

  def set_share
    @share = MatchShare.includes(:user, match: [ :player1, :player2, :sport, :challenge ]).find_by(token: params[:token])
    head :not_found unless @share&.visible?
  end
end
