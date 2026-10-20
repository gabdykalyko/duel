class PlayersController < ApplicationController
  # The list shows real names, cities and districts. Anyone could walk it
  # without an account, which in a single-city community is a safety problem,
  # not a marketing one. See InvitesController for the one public card.
  before_action :authenticate_user!

  PER_PAGE = 25
  MAX_PER_PAGE = 100

  # Ranked players first, each group by rating. PROVISIONAL_AFTER is an app
  # constant, not user input.
  CALIBRATED_FIRST = Arel.sql(
    "(ratings.matches_played >= #{Rating::PROVISIONAL_AFTER}) DESC, ratings.mu DESC"
  )

  def show
    sport = Sport.find_by!(slug: params[:sport] || "tennis")
    player = User.with_attached_photo.find(params[:id])

    # Blocked in either direction: same answer the leaderboard gives, which is
    # to act as though the player is not there.
    return head :not_found if hidden_ids.include?(player.id)

    rating = player.ratings.find_by(sport: sport)
    mine   = viewer_rating(sport) unless player.id == current_user.id

    render json: {
      player: {
        rank:                 rank_of(rating, sport, player),
        score:                rating&.public_score,
        provisional:          rating.nil? || rating.provisional?,
        matches_to_calibrate: rating&.matches_to_calibrate || Rating::PROVISIONAL_AFTER,
        confidence:           rating&.confidence || "low",
        reliability:          rating&.reliability || 0,
        even_match:           even_match(mine, rating),
        # A percentage is a score in disguise, so only between two players
        # whose scores are both public.
        win_chance:           win_chance(mine, rating),
        turnout:              player.turnout,
        # «Завсегдатай корта» — the courts this player is the regular of.
        regular_at:           CourtRegulars.as_json(player),
        matches_played:       rating&.matches_played || 0,
        level:                rating&.ntrp,
        # The one door for contact details, so there is one place to audit.
        # The leaderboard and the invite card never carry a phone.
        user:                 PublicUserSerializer.for_viewer(player, current_user).serializable_hash
      },
      meta: { sport: SportSerializer.new(sport).serializable_hash }
    }
  end

  def index
    sport = Sport.find_by!(slug: params[:sport] || "tennis")

    # PublicUserSerializer asks every user whether a photo is attached, so the
    # attachment + blob have to come along or the leaderboard is an N+1.
    ratings = Rating.where(sport: sport).joins(:user)
                    .includes(user: { photo_attachment: :blob })
    ratings = ratings.where(users: { show_in_leaderboard: true })

    # Hide users blocked in either direction (only when authenticated).
    hidden = hidden_ids
    ratings = ratings.where.not(users: { id: hidden }) if hidden.any?

    # An NTRP level filters on the band the rating sits in, not on what
    # somebody once said about themselves.
    if (level = Ntrp.normalize(params[:level]))
      ratings = ratings.where(mu: Ntrp.mu_range(level))
    end
    ratings = ratings.where(users: { district: params[:district] }) if params[:district].present?
    ratings = ratings.where(users: { city: params[:city] })         if params[:city].present?

    mine = viewer_rating(sport)

    page     = [ params.fetch(:page, 1).to_i, 1 ].max
    per_page = [ [ params.fetch(:per_page, PER_PAGE).to_i, MAX_PER_PAGE ].min, 1 ].max

    total   = ratings.count
    ratings = ratings.order(CALIBRATED_FIRST).offset((page - 1) * per_page).limit(per_page)

    render json: {
      players: ratings.each_with_index.map { |rating, idx|
        {
          # Calibrated players sort first, so a calibrated row's position is its
          # rank. A provisional player has no standing yet, so it has no rank.
          rank:                 rating.provisional? ? nil : (page - 1) * per_page + idx + 1,
          score:                rating.public_score,
          provisional:          rating.provisional?,
          matches_to_calibrate: rating.matches_to_calibrate,
          confidence:           rating.confidence,
          reliability:          rating.reliability,
          even_match:           rating.user_id == current_user.id ? false : even_match(mine, rating),
          matches_played:       rating.matches_played,
          level:                rating.ntrp,
          user:                 PublicUserSerializer.new(rating.user).serializable_hash
        }
      },
      meta: {
        page:        page,
        per_page:    per_page,
        total:       total,
        total_pages: (total / per_page.to_f).ceil,
        sport:       SportSerializer.new(sport).serializable_hash
      }
    }
  end

  private

  def viewer_rating(sport)
    current_user.ratings.find_by(sport: sport)
  end

  def even_match(mine, theirs)
    mine.present? && theirs.present? && Rating.even?(mine, theirs)
  end

  def win_chance(mine, theirs)
    return nil if mine.nil? || theirs.nil? || mine.provisional? || theirs.provisional?
    (Rating.win_chance(mine, theirs) * 100).round
  end

  def hidden_ids
    @hidden_ids ||= user_signed_in? ? current_user.hidden_user_ids : []
  end

  # Opting out of the leaderboard hides you from the list, not from a profile
  # someone reaches from a challenge or a chat — but it does mean you have no
  # standing in it, so the rank is simply absent.
  def rank_of(rating, sport, player)
    return nil if rating.nil? || rating.provisional? || !player.show_in_leaderboard

    ahead = Rating.where(sport: sport).joins(:user)
                  .where(users: { show_in_leaderboard: true })
                  .where("ratings.matches_played >= ?", Rating::PROVISIONAL_AFTER)
                  .where("ratings.mu > ?", rating.mu)
    ahead = ahead.where.not(users: { id: hidden_ids }) if hidden_ids.any?
    ahead.count + 1
  end
end
