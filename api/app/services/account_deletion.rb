# Deleting an account takes away everything that says who the player was, and
# keeps the row: opponents' matches, ratings and conversations point at it, and
# their history should not change because somebody else left (Discourse's
# UserAnonymizer makes the same trade).
#
# The phone number goes too. That ends every token at once (User.active), lets
# the number sign up afresh, and is the one thing that must not linger.
class AccountDeletion
  def self.call(user)
    new(user).call
  end

  def initialize(user)
    @user = user
  end

  def call
    return false if @user.deleted?

    User.transaction do
      @user.lock!
      OpenCommitments.release(@user)
      phone = @user.phone

      @user.update!(
        deleted_at: Time.current,
        phone: nil, phone_verified_at: nil, email: nil,
        first_name: nil, last_name: nil, bio: nil,
        city: nil, district: nil, dob: nil, gender: nil,
        show_in_leaderboard: false, show_phone_to_opponents: false
      )
      # The old card link stops resolving to anybody.
      @user.regenerate_invite_token
      @user.notifications.delete_all
      @user.court_follows.delete_all
      PhoneVerification.where(phone: phone).delete_all if phone
    end

    @user.photo.purge_later if @user.photo.attached?
    true
  end
end
