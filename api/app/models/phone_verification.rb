# A one-time code sent to a phone. The code itself is never stored — only its
# digest — so a leaked database hands out no logins.
class PhoneVerification < ApplicationRecord
  CODE_LENGTH   = 6
  EXPIRES_AFTER = 5.minutes
  MAX_ATTEMPTS  = 5

  # Each send costs money, so the ceiling is enforced here rather than only in
  # rack-attack: a cold cache must not become an open tap.
  MAX_PER_PHONE = 5
  PER_PHONE_WINDOW = 1.hour

  # A six-digit code is a small space, so hashing is deliberately slow — but not
  # in tests, where every example signs somebody in and the cost is all we would
  # be measuring.
  HASH_COST = Rails.env.test? ? BCrypt::Engine::MIN_COST : BCrypt::Engine.cost

  enum :channel, { sms: 0, whatsapp: 1, telegram: 2 }, prefix: true

  validates :phone, :code_digest, :expires_at, presence: true

  # The wait before each further code to one number inside the window: the
  # first goes at once, then 30 s, 1 min, 2 min, 5 min (Twilio's advice against
  # SMS pumping, and enough for a person whose code is a little slow).
  RESEND_WAITS = [ 0, 30, 60, 120, 300 ].map(&:seconds).freeze

  # A ceiling on every code sent in a day, whatever the number. A fuse on the
  # bill rather than a limit anyone should meet: if it trips, somebody is
  # pumping codes, and the log says so.
  def self.daily_cap = ENV.fetch("OTP_DAILY_CAP", 1000).to_i

  scope :recent_for, ->(phone) { where(phone: phone).where(created_at: PER_PHONE_WINDOW.ago..) }
  scope :live, -> { where(consumed_at: nil).where(expires_at: Time.current..) }

  class TooManyRequests < StandardError; end
  class DailyCapReached < StandardError; end

  class TooSoon < StandardError
    attr_reader :seconds

    def initialize(seconds)
      @seconds = seconds
      super("wait #{seconds}s")
    end
  end

  # Returns [record, plaintext_code]. The plaintext exists only long enough to
  # be handed to a delivery channel.
  def self.issue!(phone:, channel:, request_ip: nil)
    recent = recent_for(phone).order(:created_at).to_a
    raise TooManyRequests if recent.size >= MAX_PER_PHONE

    if (last = recent.last)
      ready_at = last.created_at + RESEND_WAITS.fetch(recent.size, RESEND_WAITS.last)
      raise TooSoon, (ready_at - Time.current).ceil if ready_at > Time.current
    end
    raise DailyCapReached if where(created_at: 1.day.ago..).count >= daily_cap

    code = SecureRandom.random_number(10**CODE_LENGTH).to_s.rjust(CODE_LENGTH, "0")
    record = create!(
      phone:       phone,
      code_digest: BCrypt::Password.create(code, cost: HASH_COST),
      channel:     channel,
      expires_at:  EXPIRES_AFTER.from_now,
      request_ip:  request_ip
    )
    [ record, code ]
  end

  # The newest live code for a number; older ones are ignored rather than
  # deleted, so a person who asked twice can still use the code that arrived.
  def self.pending_for(phone)
    live.where(phone: phone).order(created_at: :desc).first
  end

  def verify(code)
    return false if consumed? || expired? || attempts >= MAX_ATTEMPTS

    increment!(:attempts)
    return false unless BCrypt::Password.new(code_digest) == code.to_s

    update!(consumed_at: Time.current)
    true
  end

  def consumed? = consumed_at.present?
  def expired?  = expires_at < Time.current
end
