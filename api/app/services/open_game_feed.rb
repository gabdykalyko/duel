# "Кто свободен" as one viewer sees it: everyone else's open postings under
# the "I want to play tonight" filters, and the viewer's own. The API's
# GET /open_games and the site's /games both read it.
#
# Filters, any together:
# - `window`: soon (the next three hours), today, tomorrow, week;
# - `court_ids`: only those courts;
# - `level_mine`: only postings whose level range takes the viewer;
# - `near`: [lat, lng] where the viewer is now. Measured to each posting's
#   court and sorted nearest first (postings without a listed court last);
#   used for this answer only, never stored.
class OpenGameFeed
  LIMIT = 100
  TIME_ZONE = "Asia/Almaty"
  WINDOWS = %w[soon today tomorrow week].freeze

  # [lat, lng] from "43.24,76.89", or nil for anything that is not a place.
  def self.parse_near(text)
    lat, lng = text.to_s.split(",").map { |n| Float(n, exception: false) }
    [ lat, lng ] if lat && lng && lat.between?(-90, 90) && lng.between?(-180, 180)
  end

  def initialize(viewer:, sport:)
    @viewer = viewer
    @sport  = sport
    @distances = {}
  end

  # The viewer's own, including the ones already filled, until they are past.
  def mine
    fetch OpenGame.where(sport: @sport, user: @viewer).upcoming.where.not(status: :withdrawn)
  end

  def listed(city: nil, window: nil, court_ids: [], level_mine: false, near: nil)
    games = OpenGame.where(sport: @sport).listed.where.not(user: @viewer)
    # Blocked or gone, and — privately — players this one said they would not
    # play again.
    hidden = @viewer.hidden_user_ids | @viewer.not_again_ids
    games = games.where.not(user_id: hidden) if hidden.any?
    games = games.where(city: city) if city.present?
    games = within(games, window)
    games = games.where(court_id: court_ids) if court_ids.any?

    games = fetch(games)
    games = games.select { |g| viewer_rating.nil? || g.fits_level?(viewer_rating.ntrp) } if level_mine

    if near
      @distances = games.to_h { |g| [ g.id, g.court&.distance_km(*near) ] }
      games = games.sort_by { |g| [ @distances[g.id] ? 0 : 1, @distances[g.id] || 0, g.starts_at ] }
    end
    games
  end

  def serialize(game)
    OpenGameSerializer.new(game, params: { viewer: @viewer, viewer_rating: viewer_rating,
                                           distance_km: @distances[game.id] }).serializable_hash
  end

  private

  def fetch(games)
    games.includes(:sport, :challenges, :court, user: [ :ratings, { photo_attachment: :blob } ])
         .order(:starts_at).limit(LIMIT).to_a
  end

  def within(games, window)
    now = Time.current
    day = now.in_time_zone(TIME_ZONE)
    case window
    when "soon"     then games.where(starts_at: now..(now + 3.hours))
    when "today"    then games.where(starts_at: now..day.end_of_day)
    when "tomorrow" then games.where(starts_at: (day + 1.day).all_day)
    when "week"     then games.where(starts_at: now..(now + 7.days))
    else games
    end
  end

  # One query however long the feed is.
  def viewer_rating
    return @viewer_rating if defined?(@viewer_rating)

    @viewer_rating = @viewer.ratings.find_by(sport: @sport)
  end
end
