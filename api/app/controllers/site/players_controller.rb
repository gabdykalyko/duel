module Site
  # A player's card (the app's players/[id].tsx): PlayerCard, as for
  # GET /players/:id, so the phone is shown only through the one door
  # (PublicUserSerializer.for_viewer); challenging them (Challenge.issue, as
  # for POST /challenges), blocking (User#block!) and reporting (Report.file).
  # Writing is Site::ChatsController#open.
  class PlayersController < SiteController
    limit_per_player :challenge, to: 20, within: 1.hour
    limit_per_player :report, to: 20, within: 1.day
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

    # A blocked player's card is gone for the blocker too, so back to the rating.
    def block
      current_player.block!(@card.player)
      redirect_to site_rating_path, notice: t("app.block.blocked"), status: :see_other
    rescue ActionRefused => e
      back_with(alert: e.message_for_people, fallback: site_player_path(params[:id]))
    end

    # Silent to the player; with «Заодно заблокировать» their card goes too.
    def report
      block = params[:block] == "1"
      report = Report.file(current_player, @card.player, reason: params[:reason], details: params[:details], block: block)
      if !report.persisted?
        back_with(alert: report.errors.full_messages.to_sentence, fallback: site_player_path(params[:id]))
      else
        redirect_to (block ? site_rating_path : site_player_path(params[:id])), notice: t("app.report.sent"), status: :see_other
      end
    rescue ActionRefused => e
      back_with(alert: e.message_for_people, fallback: site_player_path(params[:id]))
    end

    private

    def set_card
      @section = :rating
      @card = PlayerCard.find(params[:id], viewer: current_player, sport: tennis)
      @player = @card.to_h
      @reported = current_player.reports_made.status_open.exists?(reported_id: @card.player.id)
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
