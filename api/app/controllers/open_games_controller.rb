# Postings of "I'm free then, there — who's in?". See OpenGame for why a
# response is just a challenge.
class OpenGamesController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :create, to: 10, within: 1.hour
  limit_per_player :respond, to: 20, within: 1.hour
  before_action :set_game, only: [ :show, :respond, :withdraw ]

  FEED_LIMIT = 100

  # Everyone else's open postings, soonest first. `mine=1` is the other half of
  # the page: your own, including the ones already filled, until they are past.
  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")

    games = OpenGame.where(sport: sport)
    if params[:mine].present?
      games = games.where(user: current_user).upcoming.where.not(status: :withdrawn)
    else
      games = games.listed.where.not(user: current_user)
      # Blocked or gone, and — privately — players this one said they would not
      # play again.
      hidden = current_user.hidden_user_ids | current_user.not_again_ids
      games = games.where.not(user_id: hidden) if hidden.any?
      games = games.where(city: params[:city]) if params[:city].present?
    end

    games = games.includes(:sport, :challenges, user: [ :ratings, { photo_attachment: :blob } ])
                 .order(:starts_at).limit(FEED_LIMIT)

    render json: { open_games: games.map { |g| serialize(g) } }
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

  # Answering a posting sends its author a challenge for that time and place.
  def respond
    if @game.user_id == current_user.id
      return render_error(:cant_respond_to_own_game, :unprocessable_entity)
    end
    return render_error(:open_game_closed, :unprocessable_entity) unless @game.listed?

    challenge = current_user.challenges_sent.build(
      opponent:      @game.user,
      sport:         @game.sport,
      open_game:     @game,
      scheduled_for: @game.starts_at,
      location:      @game.location,
      rated:         @game.rated,
      message:       params.dig(:open_game, :message).presence,
      proposed_at:   Time.current
    )

    begin
      saved = challenge.save
    rescue ActiveRecord::RecordNotUnique
      return render_error(:already_responded, :unprocessable_entity)
    end
    return render json: { errors: challenge.errors.full_messages }, status: :unprocessable_entity unless saved

    ChallengeExpiryJob.set(wait_until: challenge.expires_at).perform_later(challenge.id)
    Notification.create_safely(@game.user, :open_game_responded, {
      challenge_id:    challenge.id,
      open_game_id:    @game.id,
      actor_full_name: current_user.full_name,
      sport_name:      @game.sport.name(:en),
      starts_at:       @game.starts_at.iso8601,
      message:         challenge.message
    })

    render json: { challenge: ChallengeSerializer.new(challenge).serializable_hash }, status: :created
  end

  def withdraw
    return render_error(:forbidden, :forbidden) unless @game.user_id == current_user.id

    declined = @game.withdraw!
    return render_error(:invalid_state, :unprocessable_entity) if declined.nil?

    OpenGame.tell_closed(declined, current_user)
    render json: { open_game: serialize(@game) }
  end

  private

  # Blocked in either direction reads as "not there", the same answer
  # PlayersController gives.
  def set_game
    @game = OpenGame.where.not(user_id: current_user.hidden_user_ids).find(params[:id])
  end

  def serialize(game)
    OpenGameSerializer.new(game, params: { viewer: current_user, viewer_rating: viewer_rating(game.sport_id) })
                      .serializable_hash
  end

  # One query per sport however long the feed is.
  def viewer_rating(sport_id)
    @viewer_ratings ||= {}
    return @viewer_ratings[sport_id] if @viewer_ratings.key?(sport_id)

    @viewer_ratings[sport_id] = current_user.ratings.find_by(sport_id: sport_id)
  end

  def game_params
    params.require(:open_game).permit(:sport_id, :court_id, :starts_at, :city, :location, :note, :rated,
                                      :min_level, :max_level)
  end

  def render_error(key, status)
    render json: { error: I18n.t("errors.#{key}") }, status: status
  end
end
