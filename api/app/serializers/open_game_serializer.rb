# Pass the viewer: `OpenGameSerializer.new(game, params: { viewer: current_user })`.
# The author's level rides along because "is this my kind of game?" is the
# first question anyone reading the feed asks.
class OpenGameSerializer
  include Alba::Resource

  attributes :id, :starts_at, :city, :location, :court_id, :note, :created_at, :min_level, :max_level, :rated

  attribute :state do |game|
    game.state
  end

  attribute :sport do |game|
    SportSerializer.new(game.sport).serializable_hash
  end

  attribute :author do |game|
    PublicUserSerializer.new(game.user).serializable_hash
  end

  # Read from the loaded association, so a feed that preloads user ratings
  # stays one query however many postings it shows.
  attribute :author_rating do |game|
    rating = game.user.ratings.find { |r| r.sport_id == game.sport_id }
    {
      score:                rating&.public_score,
      provisional:          rating.nil? || rating.provisional?,
      matches_to_calibrate: rating&.matches_to_calibrate || Rating::PROVISIONAL_AFTER,
      level:                rating&.self_declared_level,
      reliability:          rating&.reliability || 0
    }
  end

  # Against the reader's own rating, passed as `viewer_rating`: whether the
  # posting is in their range, and whether the author is a game either could
  # win. Nil when the reader has no rating in this sport.
  # Kilometres from the viewer to the posting's court, when they asked for
  # "near me" and the court has coordinates.
  attribute :distance_km do |_game|
    params[:distance_km]&.round(1)
  end

  attribute :fits_my_level do |game|
    mine = params[:viewer_rating]
    mine && game.fits_level?(mine.level_band)
  end

  attribute :even_match do |game|
    mine = params[:viewer_rating]
    theirs = game.user.ratings.find { |r| r.sport_id == game.sport_id }
    next nil if mine.nil? || theirs.nil? || game.user_id == mine.user_id

    Rating.even?(mine, theirs)
  end

  attribute :is_mine do |game|
    params[:viewer]&.id == game.user_id
  end

  # Responses still waiting for the author. Everyone sees how many; only the
  # author answers them, from the challenges inbox like any other challenge.
  attribute :pending_responses do |game|
    game.challenges.count(&:status_pending?)
  end

  # The viewer's own live response, so the button can say "you responded"
  # instead of offering a second one the API would refuse.
  attribute :my_response do |game|
    viewer = params[:viewer]
    mine = viewer && game.challenges.find { |c| c.challenger_id == viewer.id && (c.status_pending? || c.status_accepted?) }
    mine && { challenge_id: mine.id, status: mine.status }
  end
end
