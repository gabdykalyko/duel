# The league from a player's side: what is on, signing up, the tables. Running
# a season — splitting, starting, closing early — is the operator's, in Avo.
class LeagueController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :share_recap, to: 30, within: 1.hour
  before_action :set_season, only: [ :join, :leave, :recap, :share_recap ]

  # What is on, and the viewer's last finished season (League::Season.shown_to).
  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    seasons = League::Season.shown_to(current_user, sport: sport)
    render json: { seasons: seasons.map { |s| LeagueSeasonSerializer.new(s, params: { viewer: current_user }).serializable_hash } }
  end

  def join
    entry = @season.entries.build(user: current_user)
    if entry.save
      render json: { season: serialize(@season.reload) }, status: :created
    else
      render json: { errors: entry.errors.full_messages }, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotUnique
    render json: { season: serialize(@season.reload) }
  end

  def leave
    return render json: { error: I18n.t("errors.league_started") }, status: :unprocessable_entity unless @season.withdraw(current_user)

    render json: { season: serialize(@season.reload) }
  end

  # The viewer's season in numbers: their place and their league matches.
  # Only for a player who was in a division.
  def recap
    return head :not_found unless in_a_division?

    render json: { recap: Recap.new(current_user, sport: @season.sport, season: @season).to_h }
  end

  # A link for WhatsApp or Telegram, once the season is over and the place is
  # final; asking again returns the same link (League::Season#recap_card_for).
  def share_recap
    return head :not_found unless @season.in_a_division?(current_user)

    card = @season.recap_card_for(current_user)
    return render json: { error: I18n.t("errors.invalid_state") }, status: :unprocessable_entity unless card

    render json: { share: { url: card.share.url, image_url: "#{card.share.url}/card.png", message: card.message } }
  end

  private

  def in_a_division? = @season.in_a_division?(current_user)

  def set_season
    @season = League::Season.find(params[:id])
  end

  def serialize(season)
    LeagueSeasonSerializer.new(season, params: { viewer: current_user }).serializable_hash
  end
end
