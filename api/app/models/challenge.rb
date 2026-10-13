class Challenge < ApplicationRecord
  belongs_to :challenger, class_name: "User"
  belongs_to :opponent,   class_name: "User"
  belongs_to :sport
  # Set when this challenge answers an open posting — see OpenGame.
  belongs_to :open_game, optional: true
  has_one :match, dependent: :nullify

  enum :status, {
    pending:   0,
    accepted:  1,
    declined:  2,
    cancelled: 3,
    played:    4,
    expired:   5
  }, prefix: true

  # A pending challenge nobody answered goes stale. If a time was proposed it
  # expires then — accepting after the fact means nothing; otherwise it expires
  # two weeks after it was sent.
  EXPIRE_AFTER = 14.days

  validates :proposed_at, presence: true
  validates :location, length: { maximum: 200 }, allow_blank: true
  validate :different_users
  validate :scheduled_for_is_not_in_the_past, on: :create

  scope :involving, ->(user) {
    where("challenger_id = :id OR opponent_id = :id", id: user.id)
  }

  # #expires_at as a query — the same two branches. How OverdueSweepJob finds a
  # challenge whose expiry job never ran.
  scope :past_expiry, -> {
    status_pending.where(
      "(challenges.scheduled_for IS NOT NULL AND challenges.scheduled_for <= :now) OR " \
      "(challenges.scheduled_for IS NULL AND challenges.proposed_at <= :stale)",
      now: Time.current, stale: EXPIRE_AFTER.ago
    )
  }

  def opponent_for(user)
    user.id == challenger_id ? opponent : challenger
  end

  def expires_at
    scheduled_for.presence || proposed_at + EXPIRE_AFTER
  end

  private

  def different_users
    errors.add(:opponent, :must_differ_from_challenger) if challenger_id == opponent_id
  end

  def scheduled_for_is_not_in_the_past
    return if scheduled_for.blank?
    errors.add(:scheduled_for, :must_be_in_the_future) if scheduled_for < Time.current
  end
end
