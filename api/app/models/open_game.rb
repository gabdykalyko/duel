# "Free on Saturday at nine, Almaty Arena, court is 8000 an hour and we split
# it." A challenge starts from a person; this starts from a time and a place,
# and lets whoever is free pick it up.
#
# Answering one is not a new state machine. A response is an ordinary
# challenge from the responder to the author, prefilled with this time and
# court, so accepting it, recording the match and moving the ratings all work
# the way they already do. Accepting one response fills the posting and
# declines the rest.
#
# Nothing has to expire it. A posting is listed while its time is still ahead,
# which is a WHERE clause, not a job — so there is no timer to lose and nothing
# for OverdueSweepJob to catch. The responses are challenges, and expire at the
# same moment through ChallengeExpiryJob like any other.
class OpenGame < ApplicationRecord
  belongs_to :user
  belongs_to :sport
  belongs_to :court, optional: true
  has_many :challenges, dependent: :nullify

  enum :status, { open: 0, filled: 1, withdrawn: 2 }, prefix: true

  # Who the author wants to play: a range of the same four bands the
  # onboarding answer uses. Either end left empty is open. Nobody outside it is
  # stopped from answering — the author picks anyway — but the feed says
  # whether a posting is in the reader's range (Playtomic's open matches work
  # the same way).
  # The NTRP range the author asked for ("up to 3.5"), as "3.0"; either end
  # may be open.
  attribute :min_level, Ntrp::Type.new
  attribute :max_level, Ntrp::Type.new
  validates :min_level, :max_level, inclusion: { in: Ntrp::LEVELS }, allow_nil: true

  # Enough to offer this week and next; a posting further out is a wish, not a
  # plan, and would sit at the bottom of the feed for a fortnight.
  HORIZON = 14.days

  # A player with ten postings up is advertising, not looking for a game.
  MAX_LISTED_PER_USER = 3

  NOTE_LIMIT = 300

  validates :starts_at, :city, :location, presence: true
  # The same list the profile and the leaderboard filter use, so a feed filtered
  # by the viewer's city finds what was posted there.
  validates :city, inclusion: { in: Cities::ALL }, allow_blank: true
  validates :location, length: { maximum: 200 }
  validates :note, length: { maximum: NOTE_LIMIT }
  validate :starts_in_the_future, on: :create
  validate :starts_within_horizon, on: :create
  validate :within_listed_limit, on: :create
  validate :level_range_in_order

  before_validation :fill_place_from_court
  # Players following the court hear about it (CourtFollowersJob).
  after_create_commit -> { CourtFollowersJob.perform_later(id) if court_id }
  before_validation -> { self.rated = true if rated.nil? }

  scope :upcoming, -> { where("open_games.starts_at > ?", Time.current) }
  # What the feed shows, and what counts against the limit.
  scope :listed, -> { status_open.upcoming }

  # Whether a player at NTRP `level` (Rating#ntrp) is who the author asked
  # for. A player whose level is not known yet is not turned away.
  def fits_level?(level)
    index = level && Ntrp.index(level)
    return true if index.nil?

    (min_level.nil? || index >= Ntrp.index(min_level)) &&
      (max_level.nil? || index <= Ntrp.index(max_level))
  end

  def listed?
    status_open? && starts_at > Time.current
  end

  # What a client should call this posting right now. "past" is derived, not
  # stored, because nothing runs at the moment a posting's time arrives.
  def state
    return status if !status_open? || starts_at > Time.current
    "past"
  end

  # Accepting a response. Locks the posting so two responses accepted at once
  # cannot both win; returns the responses that were declined so the caller can
  # tell those players, or nil if the posting was no longer open.
  def fill_with!(challenge)
    transaction do
      lock!
      return nil unless listed?

      update!(status: :filled)
      others = challenges.status_pending.where.not(id: challenge.id).to_a
      # Declined because the slot is taken, not because the author said no:
      # they are the bench if it frees up again (reopen!).
      others.each { |c| c.update!(status: :declined, bumped_at: Time.current) }
      others
    end
  end

  # Why a response was not sent, as an errors.* key.
  class Refused < StandardError
    attr_reader :key

    def initialize(key)
      @key = key
      super(key.to_s)
    end
  end

  # Answering a posting sends its author a challenge for that time and place;
  # returned unsaved with its errors, or refused (Refused) for one's own
  # posting, a closed one or a second answer. The API's POST
  # /open_games/:id/respond and the site both call it.
  def answer(user, message: nil)
    raise Refused, :cant_respond_to_own_game if user_id == user.id
    raise Refused, :open_game_closed unless listed?

    challenge = user.challenges_sent.build(
      opponent: self.user, sport: sport, open_game: self, scheduled_for: starts_at, location: location,
      rated: rated, message: message.presence, proposed_at: Time.current
    )
    begin
      return challenge unless challenge.save
    rescue ActiveRecord::RecordNotUnique
      raise Refused, :already_responded
    end

    ChallengeExpiryJob.set(wait_until: challenge.expires_at).perform_later(challenge.id)
    Notification.create_safely(self.user, :open_game_responded, {
      challenge_id:    challenge.id,
      open_game_id:    id,
      actor_full_name: user.full_name,
      sport_name:      sport.name(:en),
      starts_at:       starts_at.iso8601,
      message:         challenge.message
    })
    challenge
  end

  # The author takes it down and those who answered hear it. False when it
  # was no longer open.
  def take_down!
    declined = withdraw!
    return false if declined.nil?

    OpenGame.tell_closed(declined, user)
    true
  end

  # The author takes it down. Pending responses are declined, for the same
  # reason as above: they were answers to something that is no longer there.
  def withdraw!
    transaction do
      lock!
      return nil unless status_open?

      update!(status: :withdrawn)
      pending = challenges.status_pending.to_a
      pending.each { |c| c.update!(status: :declined) }
      pending
    end
  end

  # The accepted responder backed out. If the time is still ahead, the slot
  # goes back on the feed rather than quietly disappearing.
  # Those who answered and lost the slot hear that it is free again, once —
  # the bench Spond and OpenSports keep, without auto-promoting anybody: a
  # person who was free on Monday may not be on Thursday.
  def reopen!
    reopened = with_lock do
      next false unless status_filled? && starts_at > Time.current

      update!(status: :open)
      true
    end
    tell_the_bench if reopened
    reopened
  end

  # A responder whose answer stopped mattering — the author picked somebody
  # else, or took the posting down — hears it rather than watching it expire.
  def self.tell_closed(challenges, author)
    challenges.each do |c|
      Notification.create_safely(c.challenger, :open_game_closed, {
        challenge_id:    c.id,
        open_game_id:    c.open_game_id,
        actor_full_name: author.full_name,
        sport_name:      c.sport.name(:en)
      })
    end
  end

  private

  def tell_the_bench
    bench = challenges.status_declined.where.not(bumped_at: nil).includes(:challenger).to_a
    bench.each do |c|
      Notification.create_safely(c.challenger, :open_game_reopened, {
        challenge_id:    c.id,
        open_game_id:    id,
        actor_full_name: user.full_name,
        scheduled_for:   starts_at.iso8601,
        location:        location
      })
    end
    challenges.where(id: bench.map(&:id)).update_all(bumped_at: nil)
  end


  def fill_place_from_court
    # A place typed by hand that names a listed court is that court — so the
    # posting can be measured for "near me" and filtered by court.
    self.court ||= Court.matching(location, city: city) if location_changed? && location.present?
    return unless court
    self.location = court.label if location.blank?
    self.city = court.city if city.blank?
  end

  def starts_in_the_future
    return if starts_at.blank?
    errors.add(:starts_at, :must_be_in_the_future) if starts_at <= Time.current
  end

  def starts_within_horizon
    return if starts_at.blank?
    errors.add(:starts_at, :too_far_ahead, days: HORIZON.in_days.to_i) if starts_at > HORIZON.from_now
  end

  def within_listed_limit
    return unless user
    return if OpenGame.listed.where(user_id: user_id).count < MAX_LISTED_PER_USER
    errors.add(:base, :too_many_open_games, count: MAX_LISTED_PER_USER)
  end

  def level_range_in_order
    return if min_level.nil? || max_level.nil?
    return unless Ntrp.index(min_level) && Ntrp.index(max_level)
    return if Ntrp.index(min_level) <= Ntrp.index(max_level)

    errors.add(:max_level, :below_min_level)
  end
end
