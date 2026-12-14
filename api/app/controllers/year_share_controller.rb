# The page behind a shared "year in numbers" link, and its picture. Public for
# the same reason as ShareController; a sharer who is gone, or a year with no
# matches left in it, takes the card down.
class YearShareController < PublicController
  include SharePage
  self.localized = false
  before_action :set_card

  def show
    render_share_page(card: @card, url: @share.url, user: @share.user)
  end

  def image
    render_share_image(@card)
  end

  private

  def set_card
    @share = RecapShare.includes(:user).find_by(token: params[:token])
    return head :not_found unless @share&.visible?

    @card = YearCard.new(@share)
    head :not_found if @card.recap[:matches].zero?
  end
end
