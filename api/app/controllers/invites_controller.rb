# The one thing outside the sign-in wall: a single player's card, reachable only
# by the unguessable link that player chose to share. It answers with exactly
# what the leaderboard would show about them and nothing more — the same privacy
# toggles, no contact details, and no way to reach anybody else from here.
class InvitesController < ApplicationController
  def show
    player = User.active.with_attached_photo.find_by!(invite_token: params[:token])
    sport  = Sport.find_by!(slug: params[:sport] || "tennis")
    rating = player.ratings.find_by(sport: sport)

    render json: {
      player: {
        score:                rating&.public_score,
        provisional:          rating.nil? || rating.provisional?,
        matches_to_calibrate: rating&.matches_to_calibrate || Rating::PROVISIONAL_AFTER,
        matches_played:       rating&.matches_played || 0,
        user:                 PublicUserSerializer.new(player).serializable_hash
      },
      meta: { sport: SportSerializer.new(sport).serializable_hash }
    }
  end
end
