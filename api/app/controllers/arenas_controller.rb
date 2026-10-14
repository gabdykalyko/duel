# The weekend arena from both sides: players see what is on, check in, take a
# break; the host — and only the host — starts it, enters scores, cancels a
# game somebody did not come to, pauses a player who left, and closes it.
# Arenas are created in Avo.
class ArenasController < ApplicationController
  before_action :authenticate_user!
  before_action :set_arena, except: :index
  before_action :host_only, only: [ :start, :finish, :result, :cancel_game, :pause_player ]

  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    arenas = Arena.current.where(sport: sport).includes(:players, host: { photo_attachment: :blob }).order(:starts_at).to_a
    arenas.sort_by! { |a| [ a.city == current_user.city ? 0 : 1, a.starts_at ] }
    render json: { arenas: arenas.map { |a| ArenaSerializer.new(a, params: { viewer: current_user }).serializable_hash } }
  end

  def show = render_arena

  def check_in
    @arena.check_in!(current_user)
    render_arena
  rescue Arena::NotNow
    render_error(:arena_closed)
  rescue Arena::HostDoesNotPlay
    render_error(:arena_host_plays)
  end

  def pause
    @arena.pause!(current_user, ActiveModel::Type::Boolean.new.cast(params[:paused]))
    render_arena
  end

  def start
    @arena.start!
    render_arena
  rescue Arena::NotNow
    render_error(:invalid_state)
  end

  def finish
    @arena.finish!(force: true)
    render_arena
  end

  def result
    @arena.record!(@arena.games.find(params[:game_id]), params.to_unsafe_h["sets"])
    render_arena
  rescue Arena::NotNow
    render_error(:invalid_state)
  rescue ArgumentError
    render_error(:arena_no_winner)
  end

  # `absent_id`: who did not come — they go on a break.
  def cancel_game
    @arena.cancel!(@arena.games.find(params[:game_id]), absent_id: params[:absent_id].presence&.to_i)
    render_arena
  rescue Arena::NotNow, ArgumentError
    render_error(:invalid_state)
  end

  def pause_player
    @arena.pause!(User.find(params[:user_id]), ActiveModel::Type::Boolean.new.cast(params[:paused]))
    render_arena
  end

  private

  def set_arena
    @arena = Arena.find(params[:id])
  end

  def host_only
    render json: { error: I18n.t("errors.forbidden") }, status: :forbidden unless @arena.hosted_by?(current_user)
  end

  def render_arena
    render json: { arena: ArenaSerializer.new(@arena.reload, params: { viewer: current_user, detail: true, hidden: current_user.hidden_user_ids }).serializable_hash }
  end

  def render_error(key)
    render json: { error: I18n.t("errors.#{key}") }, status: :unprocessable_entity
  end
end
