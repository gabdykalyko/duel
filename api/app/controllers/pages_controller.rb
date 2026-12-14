# The landing, a player's public card and the documents
# (PublicController says what the public pages are).
class PagesController < PublicController
  # GET / and /kk
  def home
  end

  # GET /i/:token — the one player anybody can see without an account, and
  # only because they were handed the link (docs/decisions.md, "The player
  # list is closed; one card is public, by link"). It is the player's public
  # profile: exactly what the leaderboard would show, no contact details, and
  # a button that opens the app on them.
  def invite
    @personal = true
    @player = User.active.with_attached_photo.find_by(invite_token: params[:token])
    return render :invite_missing, status: :not_found unless @player

    @user = PublicUserSerializer.new(@player).serializable_hash.with_indifferent_access
    @rating = @player.ratings.joins(:sport).find_by(sports: { slug: "tennis" })
  end

  # GET /terms and /privacy (config/legal.yml), the same text the app shows.
  def document
    @document = Legal.document(params[:id], I18n.locale)
    head :not_found unless @document
  end
end
