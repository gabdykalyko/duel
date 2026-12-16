class User < ApplicationRecord
  # All that is left of Devise is the JWT plumbing: issuing tokens and
  # revoking them through the denylist. Signing in happens through the Telegram
  # bot (TelegramLoginsController), so there is no password to authenticate,
  # nothing to recover by email, and nothing to remember.
  devise :jwt_authenticatable, jwt_revocation_strategy: JwtDenylist

  # Every token, REST and socket alike, resolves its user here. A suspended or
  # deleted account resolves to nobody, so each of its tokens stops working at
  # once without a denylist entry per device.
  def self.find_for_jwt_authentication(sub)
    active.find_by(id: sub)
  end

  # The same for a cookie session (the web build): Devise checks this on every
  # request that resolves a user from the session, and signs a suspended or
  # deleted player out instead of letting the cookie outlive them.
  def active_for_authentication?
    super && !gone?
  end

  enum :gender, { male: 0, female: 1, other: 2, prefer_not_to_say: 3 }, prefix: true

  AVAILABLE_LOCALES = %w[ru kk en].freeze
  validates :locale, inclusion: { in: AVAILABLE_LOCALES }

  # The account is a Telegram id (docs/decisions.md, "One sign-in for every
  # project"). A deleted account gives it up, so the same person can start over.
  validates :telegram_id, uniqueness: true, allow_nil: true

  # The phone is an optional profile field now, there for the players who
  # share it with opponents (shares_phone_with?). Stored in one shape so that
  # the many ways people write a Kazakh mobile all compare equal.
  # Unique only once verified: an unverified number is what its owner typed,
  # and "already taken" would say whose it is (and let anybody squat it).
  validates :phone, uniqueness: { conditions: -> { where.not(phone_verified_at: nil) } }, allow_nil: true, if: :phone_verified?
  validate  :phone_is_a_kazakh_mobile
  validates :email, uniqueness: true, allow_nil: true

  normalizes :phone, with: ->(value) { value.blank? ? nil : (PhoneNumber.normalize(value) || value) }
  normalizes :email, with: ->(value) { value.presence&.strip&.downcase }

  # Lets a player hand out a link to their own card without opening the whole
  # community to anyone with a browser.
  has_secure_token :invite_token, length: 24

  # A profile photo is served to everyone who opens the leaderboard, so it has
  # to be something a browser will actually render, and small enough that the
  # list still loads on mobile data. Until now the upload took anything of any
  # size — a PDF, a 40 MB RAW file, an executable named .jpg.
  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/heic image/heif].freeze
  PHOTO_MAX_BYTES = 5.megabytes

  has_one_attached :photo

  # The backstop. MeController rejects a bad upload before a blob is ever
  # created; this catches every other way in, Avo's file field included.
  validate :photo_is_an_image_we_can_serve

  has_many :ratings, dependent: :destroy
  has_many :sports,  through: :ratings

  has_many :challenges_sent,     class_name: "Challenge", foreign_key: :challenger_id, dependent: :destroy
  has_many :challenges_received, class_name: "Challenge", foreign_key: :opponent_id,   dependent: :destroy
  has_many :court_follows, dependent: :delete_all

  has_many :blocks_made,         class_name: "Block", foreign_key: :blocker_id, dependent: :destroy
  has_many :blocks_received,     class_name: "Block", foreign_key: :blocked_id, dependent: :destroy
  has_many :blocked_users,       through: :blocks_made,     source: :blocked
  has_many :users_blocking_me,   through: :blocks_received, source: :blocker

  # A report is one-directional and invisible to the person it names.
  has_many :reports_made,        class_name: "Report", foreign_key: :reporter_id, dependent: :destroy
  has_many :reports_received,    class_name: "Report", foreign_key: :reported_id, dependent: :destroy

  has_many :notifications, dependent: :destroy
  # Phones that get push for this player (lib/push.ts in the app).
  has_many :push_devices, dependent: :delete_all
  has_many :telegram_logins, dependent: :delete_all
  has_many :open_games, dependent: :destroy

  scope :admins, -> { where(admin: true) }
  # Suspended by the operator or deleted by the player: either way, gone from
  # every list and out of reach.
  scope :active, -> { where(suspended_at: nil, deleted_at: nil) }
  scope :gone,   -> { where.not(suspended_at: nil).or(where.not(deleted_at: nil)) }

  after_create :seed_default_ratings

  # The account behind a confirmed Telegram sign-in (`from` is the Telegram
  # user the bot saw). Name and @username come from Telegram as defaults the
  # player can change; the photo follows in TelegramPhotoJob.
  def self.create_from_telegram!(from, locale:)
    create!(
      telegram_id: from["id"],
      telegram_username: from["username"].presence,
      first_name: from["first_name"].to_s.strip.first(50).presence,
      last_name: from["last_name"].to_s.strip.first(50).presence,
      locale: locale
    )
  end

  def rating_for(sport)
    ratings.find_or_create_by!(sport: sport)
  end

  def challenges;    Challenge.involving(self);    end
  def matches;       Match.involving(self);        end
  def conversations; Conversation.involving(self); end

  # Blocking, from the API (/blocks) or a player's card on the site. It
  # refuses and closes conversations that already exist (can_send_message?).
  def block!(other)
    raise ActionRefused, :cant_block_self if other.id == id

    blocks_made.find_or_create_by!(blocked_id: other.id)
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def unblock!(other_id)
    blocks_made.find_by(blocked_id: other_id)&.destroy
  end

  # "My courts": hear when somebody posts a game there (CourtFollowersJob).
  # The API's follow and unfollow, and the site's /me. Returns the follow,
  # unsaved with its errors past CourtFollow::MAX_PER_USER.
  def follow_court(court)
    follow = court_follows.find_or_initialize_by(court: court)
    follow.save
    follow
  rescue ActiveRecord::RecordNotUnique
    court_follows.find_by!(court: court)
  end

  def unfollow_court!(court_id)
    court_follows.where(court_id: court_id).delete_all
  end

  def blocked?(other)
    blocks_made.exists?(blocked_id: other.id)
  end

  def blocked_by?(other)
    blocks_received.exists?(blocker_id: other.id)
  end

  # A number is worth something only to somebody you have actually agreed to
  # meet, and only if you said it could be shared — which is what the
  # show_phone_to_opponents toggle has been promising since it was added.
  def shares_phone_with?(viewer)
    return false if viewer.nil? || viewer.id == id
    return false unless show_phone_to_opponents
    return false if blocked?(viewer) || blocked_by?(viewer)

    agreed_to_play_with?(viewer)
  end

  # "Confirmed opponent": a challenge the two of you settled on, or a match on
  # record. A pending challenge is not one — anyone may send those.
  def agreed_to_play_with?(other)
    pair = [ id, other.id ]

    Challenge.where(status: [ :accepted, :played ], challenger_id: pair, opponent_id: pair).exists? ||
      Match.where.not(status: :voided).where(player1_id: pair, player2_id: pair).exists?
  end

  # Players a ladder's reach passes over for this one (Ladder#reachable?):
  # those who blocked them, and those who are gone. Not those this player
  # blocked — blocking everybody above must not bring the top within reach.
  def ladder_passed_ids
    Block.where(blocked_id: id).pluck(:blocker_id) | User.gone.pluck(:id)
  end

  # Ids that should be excluded from leaderboards and search, and that a
  # conversation can no longer reach: blocked in either direction, or gone.
  def hidden_user_ids
    Block.where(blocker_id: id).pluck(:blocked_id) |
      Block.where(blocked_id: id).pluck(:blocker_id) |
      User.gone.pluck(:id)
  end

  # "Sign out everywhere": every token and cookie session from before now stops
  # working, and the phones signed in hear nothing more. From the bot's button
  # under a sign-in (TelegramUpdate), for somebody who confirmed a link that
  # was not theirs.
  def revoke_sessions!
    transaction do
      update!(sessions_revoked_at: Time.current)
      push_devices.delete_all
    end
  end

  # Whether a session that began at `started_at` (a Unix time, as in a JWT's
  # iat) was ended by #revoke_sessions!. No time at all counts as before.
  def sessions_revoked_since?(started_at)
    return false if sessions_revoked_at.nil?

    started_at.nil? || started_at.to_f < sessions_revoked_at.to_f
  end

  # The operator's lever, from Avo. Takes effect on the next request: every
  # token stops resolving (find_for_jwt_authentication) and the player drops out
  # of every list (hidden_user_ids).
  def suspend!(reason)
    transaction do
      lock!
      return false if suspended?

      update!(suspended_at: Time.current, suspension_reason: reason.presence)
      push_devices.delete_all # a suspended player's phone hears nothing more
      OpenCommitments.release(self)
    end
    true
  end

  def unsuspend!
    update!(suspended_at: nil, suspension_reason: nil)
  end

  # Agreed games this player turned up for, and ones they did not: a no-show
  # the other side recorded, or a cancellation inside the last day. A fact about
  # showing up, not an opinion of the person — the reason there are no stars.
  def turnout
    games = Challenge.involving(self)
    attended = games.status_played.count +
               games.status_no_show.where.not(no_show_user_id: id).count
    missed   = games.status_no_show.where(no_show_user_id: id).count +
               games.status_cancelled.where(cancelled_by_id: id, cancelled_late: true).count
    { attended: attended, missed: missed }
  end

  # The person who makes Duel, on the other end of "Write to the developer":
  # SUPPORT_USER_ID if set, otherwise the first active admin. Nil when there is
  # nobody, and the button is not offered.
  # Checked before attaching (PATCH /me/photo, the site's /me), so a rejected
  # upload never becomes a blob in storage; nil when it may go on. The
  # validation below checks the same rules again for every other way in.
  def self.photo_upload_error(upload)
    return I18n.t("errors.photo_required") if upload.blank? || !upload.respond_to?(:tempfile)

    if upload.size.to_i > PHOTO_MAX_BYTES
      return I18n.t("errors.photo_too_large", max: PHOTO_MAX_BYTES / 1.megabyte)
    end

    # What the file is, not what the request claimed — the browser-declared
    # content type is a header anyone can write by hand.
    type = Marcel::MimeType.for(upload.tempfile, name: upload.original_filename)
    return I18n.t("errors.photo_unsupported_type") unless PHOTO_CONTENT_TYPES.include?(type)

    nil
  end

  def self.support_contact
    (ENV["SUPPORT_USER_ID"].presence && active.find_by(id: ENV["SUPPORT_USER_ID"])) ||
      admins.active.order(:id).first
  end

  def support_contact? = id.present? && id == self.class.support_contact&.id

  # Opponents this player said they would not play again. Private: it only
  # keeps those players' postings out of this player's own feed.
  def not_again_ids
    MatchFeedback.where(user_id: id, again: false).joins(:match)
                 .pluck(Arel.sql("CASE WHEN matches.player1_id = #{id.to_i} THEN matches.player2_id ELSE matches.player1_id END"))
                 .uniq
  end

  def suspended? = suspended_at.present?
  def deleted?   = deleted_at.present?
  def gone?      = suspended? || deleted?

  def full_name
    [ first_name, last_name ].compact.join(" ").presence
  end

  # What someone who has not opened their surname is shown: "Айгуль С.".
  # A first name alone is too little to meet a stranger on, and a nickname is
  # less — some accountability is what makes arranging a game tolerable.
  def short_name
    return first_name.presence if last_name.blank?
    "#{first_name} #{last_name.first.upcase}.".strip.presence
  end

  def phone_verified? = phone_verified_at.present?

  # The onboarding's answer, from the app (PATCH /me/level) or the site: where
  # the search for this player's level starts. Not a rating, and refused (nil)
  # once real results exist, because by then the results know better. Raises
  # ArgumentError for a level that is not one.
  def declare_level!(level, sport: Sport.find_by!(slug: "tennis"))
    rating = rating_for(sport)
    return nil unless rating.apply_self_declared_level!(level)

    finish_onboarding!
    rating
  end

  # Skipping is a real answer too: the rating stays at the default with its
  # deviation wide open, and nobody asks again.
  def finish_onboarding!
    update!(onboarded_at: Time.current) if onboarded_at.nil?
  end

  private

  def photo_is_an_image_we_can_serve
    return unless photo.attached?

    blob = photo.blob
    return if blob.nil?

    errors.add(:photo, :unsupported_image_type) unless PHOTO_CONTENT_TYPES.include?(blob.content_type)
    if blob.byte_size.to_i > PHOTO_MAX_BYTES
      errors.add(:photo, :image_too_large, max: PHOTO_MAX_BYTES / 1.megabyte)
    end
  end

  def phone_is_a_kazakh_mobile
    return if phone.blank?
    errors.add(:phone, :not_a_kazakh_mobile) unless PhoneNumber.valid?(phone)
  end

  # Every new user gets a default rating in every active sport so they show up
  # in the leaderboard at 1500 from day one. Multi-sport-ready.
  def seed_default_ratings
    Sport.where(active: true).find_each do |sport|
      ratings.find_or_create_by!(sport: sport)
    end
  end
end
