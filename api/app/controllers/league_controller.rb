# The league from a player's side: what is on, signing up, the tables. Running
# a season — splitting, starting, closing early — is the operator's, in Avo.
class LeagueController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :share_recap, to: 30, within: 1.hour
  before_action :set_season, only: [ :join, :leave, :recap, :share_recap ]

  # Seasons open or in play in any city, and the last finished one the viewer
  # played in, so their final place stays visible.
  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    seasons = League::Season.where(sport: sport).current.order(:starts_at).to_a
    last_played = League::Season.where(sport: sport).status_finished
                                .joins(:entries).where(league_entries: { user_id: current_user.id })
                                .order(finished_at: :desc).first
    seasons << last_played if last_played

    seasons = League::Season.where(id: seasons.map(&:id))
                            .includes(:entries, divisions: { entries: { user: { photo_attachment: :blob } } })
                            .order(:status, :starts_at)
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
    return render json: { error: I18n.t("errors.league_started") }, status: :unprocessable_entity unless @season.status_registration?

    @season.entries.where(user: current_user).destroy_all
    render json: { season: serialize(@season.reload) }
  end

  # The viewer's season in numbers: their place and their league matches.
  # Only for a player who was in a division.
  def recap
    return head :not_found unless in_a_division?

    render json: { recap: Recap.new(current_user, sport: @season.sport, season: @season).to_h }
  end

  # A link for WhatsApp or Telegram, once the season is over and the place is
  # final; asking again returns the same link.
  def share_recap
    return head :not_found unless in_a_division?
    return render json: { error: I18n.t("errors.invalid_state") }, status: :unprocessable_entity unless @season.status_finished?

    share = RecapShare.find_or_create_by!(user: current_user, league_season: @season) { |s| s.year = @season.ends_at.year }
    card = YearCard.new(share)
    return render json: { error: I18n.t("errors.invalid_state") }, status: :unprocessable_entity if card.recap[:matches].zero?

    render json: { share: { url: share.url, image_url: "#{share.url}/card.png", message: card.message } }
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  private

  def in_a_division?
    @season.entries.where(user: current_user).where.not(division_id: nil).exists?
  end

  def set_season
    @season = League::Season.find(params[:id])
  end

  def serialize(season)
    LeagueSeasonSerializer.new(season, params: { viewer: current_user }).serializable_hash
  end
end
