# One press of "Войти через Telegram", on the site or in the app. The bot
# confirms it (TelegramUpdate); the client that started it collects the session
# (TelegramLoginsController#poll). The same flow as dentistry and mybudget.
#
# The token travels in a t.me link, which can be forwarded or screenshotted;
# the secret never leaves the client that made it, and only its digest is
# stored. So the link alone signs nobody in, a confirmed login hands out one
# session (claim!), and a row is dead ten minutes after it was made.
class TelegramLogin < ApplicationRecord
  TTL = 10.minutes
  TOKEN_FORMAT = /\A[A-Za-z0-9_-]{32}\z/
  MIN_SECRET_LENGTH = 32

  belongs_to :user, optional: true

  enum :status, {
    pending: "pending", confirmed: "confirmed", rejected: "rejected",
    suspended: "suspended", used: "used"
  }, prefix: true, validate: true

  validates :token, format: { with: TOKEN_FORMAT }, uniqueness: true
  validates :poll_secret_digest, presence: true
  validates :locale, inclusion: { in: User::AVAILABLE_LOCALES }

  # A day past their expiry the rows say nothing anyone needs (OverdueSweepJob).
  scope :stale, -> { where(expires_at: ...1.day.ago) }

  # The site makes the token and the secret itself, inside the click, so the
  # t.me link opens without a popup blocker in the way. The app may leave both
  # to us. Raises ArgumentError for a secret too short to be one.
  def self.start!(token:, secret:, client_info: nil, locale: "ru")
    raise ArgumentError, "secret too short" if secret.to_s.length < MIN_SECRET_LENGTH

    create!(token: token, poll_secret_digest: digest(secret), client_info: client_info.to_s.first(200).presence,
            locale: User::AVAILABLE_LOCALES.include?(locale.to_s) ? locale.to_s : "ru",
            expires_at: TTL.from_now)
  end

  def self.digest(secret)
    OpenSSL::Digest::SHA256.hexdigest(secret.to_s)
  end

  def secret_matches?(secret)
    secret.present? && ActiveSupport::SecurityUtils.secure_compare(poll_secret_digest, self.class.digest(secret))
  end

  def expired? = expires_at <= Time.current

  # Still waiting for the bot, and not too late for it.
  def open? = status_pending? && !expired?

  # "✅ Подтвердить" in the bot, by the Telegram user `from`. Finds their
  # account or makes one. Answers :confirmed, :suspended (the account exists
  # and the operator has suspended it: only somebody holding that Telegram
  # learns so) or :expired.
  def confirm_with!(from)
    created = false
    outcome = with_lock do
      next :expired unless open?

      user = User.find_by(telegram_id: from["id"])
      if user&.suspended?
        update!(user: user, status: :suspended)
        next :suspended
      end

      if user
        user.update!(telegram_username: from["username"].presence) if user.telegram_username != from["username"].presence
      else
        user = User.create_from_telegram!(from, locale: locale)
        created = true
      end
      update!(user: user, status: :confirmed, created_user: created)
      :confirmed
    end
    TelegramPhotoJob.perform_later(user_id) if created
    outcome
  rescue ActiveRecord::RecordNotUnique
    # The same Telegram confirmed two logins at the very same moment: the
    # other one made the account, so this one finds it.
    retry
  end

  # "❌ Это не я". Answers :rejected or :expired.
  def reject!
    with_lock do
      next :expired unless open?

      update!(status: :rejected)
      :rejected
    end
  end

  # Hands out a confirmed login exactly once, even to two polls at once, and
  # only within its ten minutes: one nobody collected does not wait.
  def claim!
    self.class.where(id: id, status: "confirmed", expires_at: Time.current..).update_all(status: "used", updated_at: Time.current) == 1
  end
end
