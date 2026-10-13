# The league from a player's side: what is on, signing up, the tables. Running
# a season — splitting, starting, closing early — is the operator's, in Avo.
class LeagueController < ApplicationController
  before_action :authenticate_user!
  before_action :set_season, only: [ :join, :leave ]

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

  private

  def set_season
    @season = League::Season.find(params[:id])
  end

  def serialize(season)
    LeagueSeasonSerializer.new(season, params: { viewer: current_user }).serializable_hash
  end
end
