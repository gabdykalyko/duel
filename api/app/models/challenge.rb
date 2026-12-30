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
  # Who last moved the agreed time (#schedule_by); nil while the time is the
  # one the challenge was accepted with.
  belongs_to :time_set_by, class_name: "User", optional: true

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

  # A time one player set counts against the other only if the other agreed
  # to it ("I'll be there", or set it themselves) or was told this long ahead
  # — long enough to move it or call it off before the late window. Without
  # it, moving a game to a minute from now and recording the other as absent
  # took their place on a ladder (#time_agreed_by?).
  TIME_NOTICE = LATE_CANCEL_WITHIN

  # A pending challenge nobody answered goes stale. If a time was proposed it
  # expires then — accepting after the fact means nothing; otherwise it expires
  # two weeks after it was sent.
  EXPIRE_AFTER = 14.days

  validates :proposed_at, presence: true
  validates :location, length: { maximum: 200 }, allow_blank: true
  validate :different_users
  validate :scheduled_for_is_not_in_the_past, on: :create
  # What a player sends by hand says when (.issue). Not every challenge does:
  # a ladder's is agreed after accepting, a league or arena pairing is made
  # without one, and ones sent before this rule are still open.
  validate :time_is_given, on: :sent, unless: :ladder_id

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
    save = -> { challenge.save(context: %i[create sent]) }
    saved = challenge.ladder ? challenge.ladder.with_lock(&save) : save.call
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

  # What either player does with a challenge, from the API (POST
  # /challenges/:id/…) or the site's «Игры». Each raises ActionRefused when
  # it is not this player's to do, or not now.

  # An answer to an open posting: the first one accepted takes the slot, and
  # the others are told it is gone.
  def accept_by!(user)
    raise ActionRefused, :forbidden unless opponent_id == user.id
    raise ActionRefused, :invalid_state unless status_pending?

    if open_game
      declined = nil
      Challenge.transaction do
        declined = open_game.fill_with!(self)
        raise ActiveRecord::Rollback if declined.nil?
        update!(status: :accepted, accepted_at: Time.current)
      end
      raise ActionRefused, :invalid_state if declined.nil?
      OpenGame.tell_closed(declined, user)
    else
      update!(status: :accepted, accepted_at: Time.current)
    end
    GameReminderJob.schedule_for(self)
    tell(challenger, :challenge_accepted, user)
  end

  def decline_by!(user)
    raise ActionRefused, :forbidden unless opponent_id == user.id
    raise ActionRefused, :invalid_state unless status_pending?

    update!(status: :declined)
    tell(challenger, :challenge_declined, user)
  end

  # A sent challenge can be taken back by whoever sent it. An agreed game can be
  # called off by either player — before, the one who accepted had no way out
  # but not to come. Inside the last day it counts as a late cancellation.
  def cancel_by!(user)
    if status_pending?
      raise ActionRefused, :forbidden unless challenger_id == user.id
    elsif status_accepted?
      raise ActionRefused, :forbidden unless participant?(user)
    else
      raise ActionRefused, :invalid_state
    end

    was_accepted = status_accepted?
    # Late only for a time this player agreed to: calling off a game the other
    # moved into the last day is not their late call-off.
    update!(status: :cancelled, cancelled_by: user, cancelled_late: late_to_cancel? && time_agreed_by?(user))
    if was_accepted && open_game
      # The responder backed out: the slot goes back up. The author called off
      # their own posting's game: it comes down.
      if user.id == challenger_id
        open_game.reopen!
      else
        open_game.update!(status: :withdrawn) if open_game.status_filled?
      end
    end
    tell(opponent_for(user), :challenge_cancelled, user)
  end

  # Setting or moving the time and court of an agreed game — how a league
  # pairing, which starts with neither, gets them, and how any game moves when
  # plans change. Starts the reminders over and asks both to confirm again.
  # The location is left alone unless given (`location: :keep`). False with
  # errors when the time is missing or past.
  def schedule_by(user, at:, location: :keep)
    raise ActionRefused, :forbidden unless participant?(user)
    raise ActionRefused, :invalid_state unless status_accepted? && match.nil?

    if at.nil? || at <= Time.current
      errors.add(:scheduled_for, :must_be_in_the_future)
      return false
    end

    assign_attributes(
      scheduled_for: at, time_set_by: user, time_set_at: Time.current,
      challenger_confirmed_at: nil, opponent_confirmed_at: nil,
      reminded_day_at: nil, reminded_soon_at: nil
    )
    self.location = location.to_s.strip.presence unless location == :keep
    return false unless save

    GameReminderJob.schedule_for(self)
    tell(opponent_for(user), :game_scheduled, user, scheduled_for: at.iso8601, location: self.location)
    true
  end

  # "I'll be there." Tells the other player, which is the point of it.
  def attend_by!(user)
    raise ActionRefused, :invalid_state unless confirmable_by?(user)

    confirm_attendance!(user)
    tell(opponent_for(user), :game_attending, user, scheduled_for: scheduled_for.iso8601)
  end

  # The one who came says the other did not. One side's word, so the other is
  # told at once and can report it if it is untrue; it closes the challenge and
  # counts against the absent player's turn-up. Only for a time the absent
  # player agreed to (#time_agreed_by?).
  def report_no_show_by!(user)
    raise ActionRefused, :invalid_state unless no_show_reportable_by?(user)
    raise ActionRefused, :no_show_time_not_agreed unless time_agreed_by?(opponent_for(user))

    absent = opponent_for(user)
    update!(status: :no_show, no_show_user: absent, no_show_reported_at: Time.current)
    tell(absent, :no_show_reported, user, scheduled_for: scheduled_for.iso8601)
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

  # Whether `user` agreed to the game's current time: it is the one the
  # challenge was accepted with, they set it, they said "I'll be there" to it,
  # or the other set it at least TIME_NOTICE ahead. A no-show and a late
  # call-off count against a player only then.
  def time_agreed_by?(user)
    return true if time_set_by_id.nil? || time_set_by_id == user.id || confirmed_by?(user)

    scheduled_for.present? && time_set_at.present? && time_set_at <= scheduled_for - TIME_NOTICE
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

  def tell(recipient, kind, actor, extra = {})
    Notification.create_safely(recipient, kind, {
      challenge_id: id,
      actor_full_name: actor.full_name || actor.email,
      sport_name: sport.name(:en)
    }.merge(extra))
    self
  end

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

  def time_is_given
    errors.add(:scheduled_for, :time_needed) if scheduled_for.blank?
  end

  def scheduled_for_is_not_in_the_past
    return if scheduled_for.blank?
    errors.add(:scheduled_for, :must_be_in_the_future) if scheduled_for < Time.current
  end
end
