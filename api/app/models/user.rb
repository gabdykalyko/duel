class User < ApplicationRecord
  # All that is left of Devise is the JWT plumbing: issuing tokens and
  # revoking them through the denylist. Signing in happens over one-time codes
  # (see OtpController), so there is no password to authenticate, nothing to
  # recover by email, and nothing to remember.
  devise :jwt_authenticatable, jwt_revocation_strategy: JwtDenylist

  enum :gender, { male: 0, female: 1, other: 2, prefer_not_to_say: 3 }, prefix: true

  AVAILABLE_LOCALES = %w[ru kk en].freeze
  validates :locale, inclusion: { in: AVAILABLE_LOCALES }

  # The account is the phone number. Stored in one shape so that the many ways
  # people write a Kazakh mobile all resolve to the same person.
  validates :phone, presence: true, uniqueness: true
  validate  :phone_is_a_kazakh_mobile
  validates :email, uniqueness: true, allow_nil: true

  normalizes :phone, with: ->(value) { PhoneNumber.normalize(value) || value }
  normalizes :email, with: ->(value) { value.presence&.strip&.downcase }

  # Lets a player hand out a link to their own card without opening the whole
  # community to anyone with a browser.
  has_secure_token :invite_token, length: 24

  has_one_attached :photo

  has_many :ratings, dependent: :destroy
  has_many :sports,  through: :ratings

  has_many :challenges_sent,     class_name: "Challenge", foreign_key: :challenger_id, dependent: :destroy
  has_many :challenges_received, class_name: "Challenge", foreign_key: :opponent_id,   dependent: :destroy

  has_many :blocks_made,         class_name: "Block", foreign_key: :blocker_id, dependent: :destroy
  has_many :blocks_received,     class_name: "Block", foreign_key: :blocked_id, dependent: :destroy
  has_many :blocked_users,       through: :blocks_made,     source: :blocked
  has_many :users_blocking_me,   through: :blocks_received, source: :blocker

  # A report is one-directional and invisible to the person it names.
  has_many :reports_made,        class_name: "Report", foreign_key: :reporter_id, dependent: :destroy
  has_many :reports_received,    class_name: "Report", foreign_key: :reported_id, dependent: :destroy

  has_many :notifications, dependent: :destroy

  scope :admins, -> { where(admin: true) }

  after_create :seed_default_ratings

  def rating_for(sport)
    ratings.find_or_create_by!(sport: sport)
  end

  def challenges;    Challenge.involving(self);    end
  def matches;       Match.involving(self);        end
  def conversations; Conversation.involving(self); end

  def blocked?(other)
    blocks_made.exists?(blocked_id: other.id)
  end

  def blocked_by?(other)
    blocks_received.exists?(blocker_id: other.id)
  end

  # Either-direction: ids that should be excluded from leaderboards/search.
  def hidden_user_ids
    Block.where(blocker_id: id).pluck(:blocked_id) |
      Block.where(blocked_id: id).pluck(:blocker_id)
  end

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

  private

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
