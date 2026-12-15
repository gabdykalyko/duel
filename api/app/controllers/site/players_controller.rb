module Site
  # A player's card (the app's players/[id].tsx): PlayerCard, as for
  # GET /players/:id, so the phone is shown only through the one door
  # (PublicUserSerializer.for_viewer). Challenging, writing, blocking and
  # reporting stay on the card in the app until the site has them.
  class PlayersController < SiteController
    def show
      @section = :rating
      @card = PlayerCard.find(params[:id], viewer: current_player, sport: tennis)
      @player = @card.to_h
    rescue ActiveRecord::RecordNotFound
      render :not_found, status: :not_found
    end
  end
end
