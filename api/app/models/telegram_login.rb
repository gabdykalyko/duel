# One press of "Войти через Telegram", on the site or in the app. The bot
# confirms it (TelegramUpdate); the client that started it collects the session
# (TelegramLoginsController#poll). The same flow as dentistry and mybudget.
#
# The token travels in a t.me link, which can be forwarded or screenshotted;
# the secret never leaves the client that made it, and only its digest is
# stored. So the link alone signs nobody in, a confirmed login hands out one
# session (claim!), and a row is dead ten minutes after it was made.
#
# A client that can show a code (`match_code`) gets two digits to put on its
# screen; the bot offers them among decoys, so pressing a button on a link
# somebody sent is not enough. The phone app shows none yet and keeps the
# one-button confirmation.
class TelegramLogin < ApplicationRecord
  TTL = 10.minutes
  TOKEN_FORMAT = /\A[A-Za-z0-9_-]{32}\z/
  MIN_SECRET_LENGTH = 32
  # How long after the first answer the same secret gets the sign-in again:
  # a phone coming back from Telegram loses that answer often enough.
  REPEAT_WINDOW = 60.seconds

  belongs_to :user, optional: true

  enum :status, {
    pending: "pending", confirmed: "confirmed", rejected: "rejected",
    suspended: "suspended", used: "used"
  }, prefix: true, validate: true

  validates :token, format: { with: TOKEN_FORMAT }, uniqueness: true
  validates :poll_secret_digest, presence: true
  validates :locale, inclusion: { in: User::AVAILABLE_LOCALES }

  # Every sign-in asks for the code, whatever the client says. Off while app
  # builds that cannot show one are installed (docs/decisions.md).
  def self.code_required? = ENV["TELEGRAM_CODE_REQUIRED"] == "on"

  # A day past their expiry the rows say nothing anyone needs (OverdueSweepJob).
  scope :stale, -> { where(expires_at: ...1.day.ago) }

  # The site makes the token and the secret itself, inside the click, so the
  # t.me link opens without a popup blocker in the way. The app may leave both
  # to us. Raises ArgumentError for a secret too short to be one.
  def self.start!(token:, secret:, client_info: nil, locale: "ru", match_code: false)
    raise ArgumentError, "secret too short" if secret.to_s.length < MIN_SECRET_LENGTH

    create!(token: token, poll_secret_digest: digest(secret), client_info: client_info.to_s.first(200).presence,
            locale: User::AVAILABLE_LOCALES.include?(locale.to_s) ? locale.to_s : "ru",
            match_code: match_code, expires_at: TTL.from_now)
  end

  def self.digest(secret)
    OpenSSL::Digest::SHA256.hexdigest(secret.to_s)
  end

  def secret_matches?(secret)
    secret.present? && ActiveSupport::SecurityUtils.secure_compare(poll_secret_digest, self.class.digest(secret))
  end

  def expired? = expires_at <= Time.current

  # The two digits, derived from the token: nothing more to store.
  def code = (10 + (token_hmac("code").unpack1("N") % 90)).to_s

  def code_matches?(given) = ActiveSupport::SecurityUtils.secure_compare(given.to_s, code)

  # The bot's three buttons: the code and two others, in number order. The
  # others come from the token too: drawn at random, asking the bot twice
  # showed which number stayed.
  def code_choices
    others = (10..99).map(&:to_s) - [ code ]
    first, second = token_hmac("decoys").unpack("N2")
    [ code, others.delete_at(first % others.size), others[second % others.size] ].sort
  end

  # Still waiting for the bot, and not too late for it.
  def open? = status_pending? && !expired?

  # "✅ Подтвердить" in the bot, by the Telegram user `from`. Finds their
  # account or makes one. Answers :confirmed, :suspended (the account exists
  # and the operator has suspended it: only somebody holding that Telegram
  # learns so), :expired, or :wrong_code — which closes the attempt.
  def confirm_with!(from, code = nil)
    created = false
    outcome = with_lock do
      next :expired unless open?

      if match_code && !code_matches?(code)
        update!(status: :rejected)
        next :wrong_code
      end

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

  # A collected login asked for once more: the answer did not arrive. Only
  # within REPEAT_WINDOW, and never for an account that has since been
  # suspended, deleted or signed out everywhere. The secret is the caller's to
  # check, as for the first answer.
  def repeatable?
    status_used? && updated_at > REPEAT_WINDOW.ago && !user.gone? && !user.sessions_revoked_since?(created_at.to_f)
  end

  private

  def token_hmac(purpose)
    OpenSSL::HMAC.digest("SHA256", Rails.application.secret_key_base, "telegram-login-#{purpose}:#{token}")
  end
end
