# A new posting at a court: tell the players who follow it. Not the author,
# nobody either side blocked, nobody gone, nobody who said they would not play
# the author again, nobody the posting's level range leaves out — and nobody
# more than DAILY_LIMIT times a day, so following a busy court stays useful.
class CourtFollowersJob < ApplicationJob
  queue_as :default

  DAILY_LIMIT = 3

  def perform(open_game_id)
    game = OpenGame.includes(:court, :user).find_by(id: open_game_id)
    return unless game&.court && game.status_open? && game.starts_at.future?

    author = game.user
    followers = User.active.where(id: CourtFollow.where(court_id: game.court_id).select(:user_id)).where.not(id: author.id)
    blocked = Block.where(blocker_id: author.id).pluck(:blocked_id) | Block.where(blocked_id: author.id).pluck(:blocker_id)
    # Followers who said, after a match with the author, they would not again.
    not_again = MatchFeedback.where(user_id: followers.select(:id), again: false).joins(:match)
                             .where("matches.player1_id = :id OR matches.player2_id = :id", id: author.id).pluck(:user_id)
    ratings = Rating.where(sport_id: game.sport_id, user_id: followers.select(:id)).index_by(&:user_id)
    busy = Notification.kind_open_game_nearby.where(user_id: followers.select(:id), created_at: 1.day.ago..)
                       .group(:user_id).count

    followers.where.not(id: blocked + not_again).find_each do |user|
      next if busy.fetch(user.id, 0) >= DAILY_LIMIT
      rating = ratings[user.id]
      next if rating && !game.fits_level?(rating.level_band)

      Notification.create_safely(user, :open_game_nearby, {
        open_game_id: game.id, court_label: game.court.label, actor_full_name: author.full_name,
        scheduled_for: game.starts_at.iso8601, location: game.location
      })
    end
  end
end
