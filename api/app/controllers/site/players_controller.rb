module Site
  # A player's card (the app's players/[id].tsx): PlayerCard, as for
  # GET /players/:id, so the phone is shown only through the one door
  # (PublicUserSerializer.for_viewer); and challenging them, through
  # Challenge.issue as for POST /challenges. Writing, blocking and reporting
  # stay on the card in the app until the site has them.
  class PlayersController < SiteController
    limit_per_player :challenge, to: 20, within: 1.hour
    before_action :set_card

    def show
      @challenge = Challenge.new(rated: true)
    end

    # The form under «Вызвать»: when (optional), where, a message, rated. A
    # refusal shows the form again with what was typed.
    def challenge
      @challenge = Challenge.issue(current_player, challenge_params)
      if @challenge.persisted?
        redirect_to site_player_path(params[:id]), notice: t("app.challenges.sent"), status: :see_other
      else
        render :show, status: :unprocessable_entity
      end
    rescue Challenge::Blocked
      back_with(alert: t("errors.challenge_blocked"), fallback: site_player_path(params[:id]))
    end

    private

    def set_card
      @section = :rating
      @card = PlayerCard.find(params[:id], viewer: current_player, sport: tennis)
      @player = @card.to_h
      @courts = Court.active.in_city(current_player.city.presence_in(Cities::ALL)).order(:name).to_a
    rescue ActiveRecord::RecordNotFound
      render :not_found, status: :not_found
    end

    def challenge_params
      at = params[:scheduled_for].presence
      {
        opponent_id: params[:id], sport_id: tennis.id,
        scheduled_for: at && ActiveSupport::TimeZone[SiteHelper::ZONE].parse(at),
        location: params[:location].to_s.strip.presence, message: params[:message].to_s.strip.presence,
        rated: params[:rated] == "1"
      }
    end
  end
end
