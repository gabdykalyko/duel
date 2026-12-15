# A player's card as one viewer sees it: the rank, the score, how sure it is,
# turn-up, the courts they are a regular of, and the contact details only
# through PublicUserSerializer.for_viewer — the one door for a phone. The
# API's GET /players/:id and the site's /players/:id both read it.
#
#   PlayerCard.find(params[:id], viewer: current_user).to_h
class PlayerCard
  # Blocked in either direction: same answer the leaderboard gives, which is
  # to act as though the player is not there.
  def self.find(id, viewer:, sport: Sport.find_by!(slug: "tennis"))
    card = new(User.with_attached_photo.find(id), viewer: viewer, sport: sport)
    raise ActiveRecord::RecordNotFound if card.hidden?

    card
  end

  attr_reader :player, :sport

  def initialize(player, viewer:, sport:)
    @player = player
    @viewer = viewer
    @sport  = sport
  end

  def me? = player.id == @viewer.id
  def hidden? = hidden_ids.include?(player.id)

  def to_h
    rating = player.ratings.find_by(sport: sport)
    mine   = @viewer.ratings.find_by(sport: sport) unless me?

    {
      rank:                 rank_of(rating),
      score:                rating&.public_score,
      provisional:          rating.nil? || rating.provisional?,
      matches_to_calibrate: rating&.matches_to_calibrate || Rating::PROVISIONAL_AFTER,
      confidence:           rating&.confidence || "low",
      reliability:          rating&.reliability || 0,
      even_match:           mine.present? && rating.present? && Rating.even?(mine, rating),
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
      user:                 PublicUserSerializer.for_viewer(player, @viewer).serializable_hash
    }
  end

  private

  def hidden_ids = @hidden_ids ||= @viewer.hidden_user_ids

  def win_chance(mine, theirs)
    return nil if mine.nil? || theirs.nil? || mine.provisional? || theirs.provisional?

    (Rating.win_chance(mine, theirs) * 100).round
  end

  # Opting out of the leaderboard hides you from the list, not from a profile
  # someone reaches from a challenge or a chat — but it does mean you have no
  # standing in it, so the rank is simply absent.
  def rank_of(rating)
    return nil if rating.nil? || rating.provisional? || !player.show_in_leaderboard

    hidden = hidden_ids
    ahead = Rating.where(sport: sport).joins(:user)
                  .where(users: { show_in_leaderboard: true })
                  .where("ratings.matches_played >= ?", Rating::PROVISIONAL_AFTER)
                  .where("ratings.mu > ?", rating.mu)
    ahead = ahead.where.not(users: { id: hidden }) if hidden.any?
    ahead.count + 1
  end
end
