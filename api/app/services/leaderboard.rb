# The rating table as a viewer sees it: who is listed under the filters, a page
# of it, how many are still calibrating and the viewer's own standing. The
# API's GET /players and the site's /rating both read it, so the two can never
# disagree about who is #13.
#
#   Leaderboard.new(viewer: user, sport: tennis, level: "3.5", city: "Алматы")
#              .page(standing: "ranked", page: 1, per_page: 25)
class Leaderboard
  # Ranked players first, each group by rating. PROVISIONAL_AFTER is an app
  # constant, not user input.
  # A tie on the rating is settled by who got there first (the older rating),
  # so a page and the viewer's own standing agree on who is #13 and who is #14.
  CALIBRATED_FIRST = Arel.sql(
    "(ratings.matches_played >= #{Rating::PROVISIONAL_AFTER}) DESC, ratings.mu DESC, ratings.id ASC"
  )

  STANDINGS = %w[ranked calibrating].freeze

  attr_reader :sport

  def initialize(viewer:, sport:, level: nil, city: nil, district: nil)
    @viewer   = viewer
    @sport    = sport
    @level    = Ntrp.normalize(level)
    @city     = city.presence
    @district = district.presence
  end

  # `standing`: the ranked table, or the players still calibrating
  # («Новички»). Anything else means both, ranked first, which is what the
  # clients already on phones ask for.
  def page(standing: nil, page: 1, per_page: 25)
    ratings = case standing
    when "ranked"      then ranked
    when "calibrating" then calibrating
    else listed
    end

    total   = ratings.count
    ratings = ratings.order(CALIBRATED_FIRST).offset((page - 1) * per_page).limit(per_page)

    {
      players: ratings.each_with_index.map { |rating, idx| row(rating, (page - 1) * per_page + idx + 1) },
      meta: {
        page:        page,
        per_page:    per_page,
        total:       total,
        total_pages: (total / per_page.to_f).ceil,
        sport:       SportSerializer.new(sport).serializable_hash,
        # For the «Новички · 12» tab, under the same filters.
        calibrating: calibrating.count,
        # «Вы · #14 · до #13 — 0.04» and who is catching you up, under the
        # same filters as the list, whatever page or tab is showing.
        you:         standing_of(mine)
      }
    }
  end

  private

  def row(rating, position)
    {
      # Calibrated players sort first, so a calibrated row's position is its
      # rank. A provisional player has no standing yet, so it has no rank.
      rank:                 rating.provisional? ? nil : position,
      score:                rating.public_score,
      provisional:          rating.provisional?,
      matches_to_calibrate: rating.matches_to_calibrate,
      confidence:           rating.confidence,
      reliability:          rating.reliability,
      even_match:           rating.user_id == @viewer.id ? false : (mine.present? && Rating.even?(mine, rating)),
      matches_played:       rating.matches_played,
      level:                rating.ntrp,
      user:                 PublicUserSerializer.new(rating.user).serializable_hash
    }
  end

  # Everyone the leaderboard may list under the filters: opted in, not
  # blocked either way, in the city, district or NTRP band asked for.
  def listed
    @listed ||= begin
      # PublicUserSerializer asks every user whether a photo is attached, so
      # the attachment + blob have to come along or the table is an N+1.
      ratings = Rating.where(sport: sport).joins(:user)
                      .includes(user: { photo_attachment: :blob })
                      .where(users: { show_in_leaderboard: true })
      hidden = @viewer.hidden_user_ids
      ratings = ratings.where.not(users: { id: hidden }) if hidden.any?
      # An NTRP level filters on the band the rating sits in, not on what
      # somebody once said about themselves.
      ratings = ratings.where(mu: Ntrp.mu_range(@level)) if @level
      ratings = ratings.where(users: { district: @district }) if @district
      ratings = ratings.where(users: { city: @city }) if @city
      ratings
    end
  end

  def ranked      = listed.where("ratings.matches_played >= ?", Rating::PROVISIONAL_AFTER)
  def calibrating = listed.where("ratings.matches_played < ?", Rating::PROVISIONAL_AFTER)

  def mine
    return @mine if defined?(@mine)

    @mine = @viewer.ratings.find_by(sport: sport)
  end

  # The viewer's place in the ranked table, the player one place up and the
  # one right behind. Nil when the viewer is not in the table: still
  # calibrating, opted out, or filtered out (another city).
  def standing_of(mine)
    return nil if mine.nil? || mine.provisional?
    return nil unless ranked.exists?(id: mine.id)

    above  = ranked.where("ratings.mu > :mu OR (ratings.mu = :mu AND ratings.id < :id)", mu: mine.mu, id: mine.id)
    below  = ranked.where("ratings.mu < :mu OR (ratings.mu = :mu AND ratings.id > :id)", mu: mine.mu, id: mine.id)
    rank   = above.count + 1
    ahead  = above.reorder("ratings.mu ASC, ratings.id DESC").first
    behind = below.reorder("ratings.mu DESC, ratings.id ASC").first

    {
      rank:   rank,
      score:  mine.public_score,
      ahead:  ahead && neighbour(ahead, mine, rank - 1),
      behind: behind && neighbour(behind, mine, rank + 1)
    }
  end

  # The gap is on the NTRP scale, as the scores are, and never shows as 0.00:
  # two players a hair apart are still a place apart.
  def neighbour(rating, mine, rank)
    {
      rank:  rank,
      score: rating.public_score,
      gap:   [ Ntrp.scale_delta((rating.mu - mine.mu).abs), 0.01 ].max,
      user:  PublicUserSerializer.new(rating.user).serializable_hash
    }
  end
end
