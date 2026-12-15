class Challenge < ApplicationRecord
  belongs_to :challenger, class_name: "User"
  belongs_to :opponent,   class_name: "User"
  belongs_to :sport
  # Set when this challenge answers an open posting — see OpenGame.
  belongs_to :open_game, optional: true
  # Set on the pairings a league season creates — see League::Season.
  belongs_to :league_division, class_name: "League::Division", optional: true
  # Set on a ladder challenge — see Ladder.
  belongs_to :ladder, optional: true
  # The listed court the place names, found from the text — see #link_court.
  belongs_to :court, optional: true
  has_one :match, dependent: :nullify

  enum :status, {
    pending:   0,
    accepted:  1,
    declined:  2,
    cancelled: 3,
    played:    4,
    expired:   5,
    # The game was agreed and one of them did not come; recorded by the other.
    no_show:   6
  }, prefix: true

  belongs_to :cancelled_by, class_name: "User", optional: true
  belongs_to :no_show_user, class_name: "User", optional: true

  # Reminders before an agreed game (Spond and Meetup both remind; a free game
  # is missed about a third more often than a paid one). Each is sent only if
  # the game was agreed before its window opened — a game accepted an hour
  # before it starts needs no "tomorrow" message — and only until the next
  # window opens, so a lost job caught late never says "tomorrow" on the day.
  REMINDERS = {
    "day"  => { before: 24.hours, until: 2.hours, column: :reminded_day_at },
    "soon" => { before: 2.hours,  until: 0.hours, column: :reminded_soon_at }
  }.freeze

  # Calling a game off inside this is a late cancellation, and counts against
  # turn-up the way a no-show does (Playtomic's line, too).
  LATE_CANCEL_WITHIN = 24.hours

  # How long after the agreed time the one who came can say the other did not.
  NO_SHOW_WINDOW = 7.days

  # A pending challenge nobody answered goes stale. If a time was proposed it
  # expires then — accepting after the fact means nothing; otherwise it expires
  # two weeks after it was sent.
  EXPIRE_AFTER = 14.days

  validates :proposed_at, presence: true
  validates :location, length: { maximum: 200 }, allow_blank: true
  validate :different_users
  validate :scheduled_for_is_not_in_the_past, on: :create

  validate :ladder_allows_it, on: :create, if: :ladder
  # Whether it moves ratings is agreed before the game and stays agreed: a
  # loss must not turn friendly afterwards. League, ladder and arena games
  # are always rated.
  validate :rated_is_fixed, on: :update
  validate :competition_is_rated
  validates :ladder, presence: true, if: -> { ladder_id.present? }

  before_validation :link_court, if: :location_changed?
  before_validation -> { self.rated = true if rated.nil? }
  before_validation -> { self.sport = ladder.sport }, on: :create, if: :ladder
  after_update_commit -> { ladder.settle(self) }, if: -> { ladder && saved_change_to_status? }
  # Challenging somebody is coming back: a player away cannot be challenged
  # while challenging others.
  after_create_commit -> { ladder.rungs.where(user_id: challenger_id).update_all(away_until: nil) }, if: :ladder

  scope :involving, ->(user) {
    where("challenger_id = :id OR opponent_id = :id", id: user.id)
  }

  # #expires_at as a query — the same two branches. How OverdueSweepJob finds a
  # challenge whose expiry job never ran.
  scope :past_expiry, -> {
    status_pending.where(
      "(challenges.ladder_id IS NULL AND challenges.scheduled_for IS NOT NULL AND challenges.scheduled_for <= :now) OR " \
      "(challenges.ladder_id IS NULL AND challenges.scheduled_for IS NULL AND challenges.proposed_at <= :stale) OR " \
      "(challenges.ladder_id IS NOT NULL AND challenges.proposed_at <= :unanswered)",
      now: Time.current, stale: EXPIRE_AFTER.ago, unanswered: Ladder::ANSWER_WITHIN.ago
    )
  }

  # Accepted games whose reminder is due and unsent — how OverdueSweepJob
  # catches a reminder whose job was lost.
  scope :due_reminder, ->(kind) {
    window = REMINDERS.fetch(kind)
    status_accepted.where(window[:column] => nil)
                   .where(scheduled_for: (Time.current + window[:until])..(Time.current + window[:before]))
                   .where("challenges.accepted_at < challenges.scheduled_for - make_interval(secs => ?)", window[:before].to_i)
  }

  # Two players who may not talk may not challenge each other either.
  class Blocked < StandardError; end

  # Sending a challenge, from the API (POST /challenges) or the site: saved,
  # its expiry queued and the opponent told; or returned unsaved with its
  # errors. `attrs` are the permitted challenge params.
  def self.issue(challenger, attrs)
    opponent = User.find_by(id: attrs[:opponent_id])
    raise Blocked if opponent && !Conversation.allowed_between?(challenger, opponent)

    challenge = challenger.challenges_sent.build(attrs)
    challenge.proposed_at = Time.current
    # On a ladder, two challenges at once must not both find a player free.
    saved = challenge.ladder ? challenge.ladder.with_lock { challenge.save } : challenge.save
    return challenge unless saved

    ChallengeExpiryJob.set(wait_until: challenge.expires_at).perform_later(challenge.id)
    Notification.create_safely(challenge.opponent, :challenge_received, {
      challenge_id: challenge.id,
      actor_full_name: challenger.full_name || challenger.email,
      sport_name: challenge.sport.name(:en),
      message: challenge.message
    })
    challenge
  end

  def participant?(user)
    user.id == challenger_id || user.id == opponent_id
  end

  def reminder_due?(kind)
    window = REMINDERS.fetch(kind)
    status_accepted? && scheduled_for.present? && self[window[:column]].nil? &&
      accepted_at.present? && accepted_at < scheduled_for - window[:before] &&
      Time.current.between?(scheduled_for - window[:before], scheduled_for - window[:until])
  end

  def confirmed_by?(user)
    (user.id == challenger_id ? challenger_confirmed_at : opponent_confirmed_at).present?
  end

  # "I'll be there" is only for an agreed game with a time still ahead.
  def confirmable_by?(user)
    participant?(user) && status_accepted? && scheduled_for.present? &&
      scheduled_for > Time.current && !confirmed_by?(user)
  end

  def confirm_attendance!(user)
    column = user.id == challenger_id ? :challenger_confirmed_at : :opponent_confirmed_at
    update!(column => Time.current)
  end

  # Only once the time has come and gone, only for a while after, and only if
  # nothing was played: a recorded match settles that both were there.
  def no_show_reportable_by?(user)
    participant?(user) && status_accepted? && scheduled_for.present? &&
      Time.current.between?(scheduled_for, scheduled_for + NO_SHOW_WINDOW) && match.nil?
  end

  def late_to_cancel?
    status_accepted? && scheduled_for.present? && scheduled_for - Time.current < LATE_CANCEL_WITHIN
  end

  def opponent_for(user)
    user.id == challenger_id ? opponent : challenger
  end

  # A ladder challenge has exactly a week to be answered. It carries no time
  # (that is agreed after accepting), so a challenger cannot make it lapse —
  # and take the place — by proposing a time minutes away.
  def expires_at
    return proposed_at + Ladder::ANSWER_WITHIN if ladder_id

    scheduled_for.presence || proposed_at + EXPIRE_AFTER
  end

  private

  def rated_is_fixed
    errors.add(:rated, :fixed) if rated_changed?
  end

  def competition_is_rated
    errors.add(:rated, :must_be_rated) if !rated && (ladder_id || league_division_id)
  end

  def ladder_allows_it
    errors.add(:base, :ladder_no_time) if scheduled_for.present?
    reason = opponent && challenger && ladder.refusal(challenger, opponent)
    errors.add(:base, reason, reach: ladder.reach) if reason
  end

  # A posting picked its court from the list, so that one stands while the
  # place is the posting's; otherwise whatever the text names, or nothing.
  def link_court
    self.court =
      if open_game&.court && location == open_game.location then open_game.court
      else Court.matching(location, city: challenger&.city)
      end
  end

  def different_users
    errors.add(:opponent, :must_differ_from_challenger) if challenger_id == opponent_id
  end

  def scheduled_for_is_not_in_the_past
    return if scheduled_for.blank?
    errors.add(:scheduled_for, :must_be_in_the_future) if scheduled_for < Time.current
  end
end
