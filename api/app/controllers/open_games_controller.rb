# Postings of "I'm free then, there — who's in?". See OpenGame for why a
# response is just a challenge.
class OpenGamesController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :create, to: 10, within: 1.hour
  limit_per_player :respond, to: 20, within: 1.hour
  before_action :set_game, only: [ :show, :respond, :withdraw ]

  # Everyone else's open postings, soonest first, under the filters
  # OpenGameFeed describes (`when`, `court_ids` as "3,5", `level=mine`,
  # `near` as "43.24,76.89", `city`). `mine=1` is the other half of the page:
  # your own, including the ones already filled, until they are past.
  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    @feed = OpenGameFeed.new(viewer: current_user, sport: sport)

    games = if params[:mine].present?
      @feed.mine
    else
      @feed.listed(city: params[:city], window: params[:when], court_ids: court_ids,
                   level_mine: params[:level] == "mine", near: OpenGameFeed.parse_near(params[:near]))
    end

    render json: { open_games: games.map { |g| @feed.serialize(g) } }
  end

  def show
    render json: { open_game: serialize(@game) }
  end

  def create
    game = current_user.open_games.build(game_params)
    if game.save
      render json: { open_game: serialize(game) }, status: :created
    else
      render json: { errors: game.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # Answering a posting sends its author a challenge for that time and place
  # (OpenGame#answer, shared with the site).
  def respond
    challenge = @game.answer(current_user, message: params.dig(:open_game, :message))
    return render json: { errors: challenge.errors.full_messages }, status: :unprocessable_entity unless challenge.persisted?

    render json: { challenge: ChallengeSerializer.new(challenge).serializable_hash }, status: :created
  rescue OpenGame::Refused => e
    render_error(e.key, :unprocessable_entity)
  end

  def withdraw
    return render_error(:forbidden, :forbidden) unless @game.user_id == current_user.id
    return render_error(:invalid_state, :unprocessable_entity) unless @game.take_down!

    render json: { open_game: serialize(@game) }
  end

  private

  # Blocked in either direction reads as "not there", the same answer
  # PlayersController gives.
  def set_game
    @game = OpenGame.where.not(user_id: current_user.hidden_user_ids).find(params[:id])
  end

  def serialize(game)
    OpenGameFeed.new(viewer: current_user, sport: game.sport).serialize(game)
  end

  def court_ids
    @court_ids ||= params[:court_ids].to_s.split(",").filter_map { |id| Integer(id, exception: false) }
  end

  def game_params
    params.require(:open_game).permit(:sport_id, :court_id, :starts_at, :city, :location, :note, :rated,
                                      :min_level, :max_level)
  end

  def render_error(key, status)
    render json: { error: I18n.t("errors.#{key}") }, status: status
  end
end
