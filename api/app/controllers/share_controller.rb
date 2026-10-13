# The page behind a shared match link, and its picture. Public: WhatsApp and
# Telegram fetch both without an account to build the preview. Nothing here
# answers for a link nobody made, and a voided match or a sharer who is gone
# takes the card down.
class ShareController < ApplicationController
  include SharePage
  before_action :set_share

  def show
    card = MatchCard.new(@share)
    render_share_page(card: card, url: @share.url, cta_url: share_join_url(@share.user, card.locale))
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
