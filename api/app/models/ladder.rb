# A club ladder (ClubSpark / LTA, DUPR's club ladders): players stand in an
# order, you challenge somebody up to `reach` places above you, and a win takes
# their place — everybody in between steps down one. A loss changes nothing.
#
# A challenge you will not answer is a challenge you lose: declining it, letting
# it lapse (ANSWER_WITHIN) or calling the agreed game off hands the challenger
# your place without a game. Otherwise the top of a ladder could sit on it. The
# way out that is not a loss is going away — up to MAX_AWAY, nobody can
# challenge you, and you keep your place.
#
# A ladder challenge is an ordinary Challenge with ladder_id, so arranging,
# reminders, recording and confirming are the usual loop and the match moves
# ratings like any other. #settle moves the ladder once per challenge, when it
# ends (Challenge#settle_ladder, and RatingRecalculator for a confirmed match).
# Operators create ladders in Avo; players join and leave themselves.
class Ladder < ApplicationRecord
  belongs_to :sport
  has_many :rungs, -> { order(:position) }, class_name: "Ladder::Rung", dependent: :destroy
  has_many :challenges, dependent: :nullify

  ANSWER_WITHIN = 7.days
  # An agreed ladder game nobody records stops holding the two of them after this.
  PLAY_WITHIN = 14.days
  MAX_AWAY = 30.days
  REACH = (1..10)

  validates :name, :city, presence: true
  validates :city, inclusion: { in: Cities::ALL }, allow_blank: true
  validates :reach, inclusion: { in: REACH }

  scope :active, -> { where(active: true) }

  def join!(user)
    transaction do
      lock!
      rungs.find_by(user: user) || rungs.create!(user: user, position: (rungs.maximum(:position) || 0) + 1)
    end
  end

  # The operator's start for a club that already has an order in mind: whoever
  # is on it, strongest rating first.
  def seed_by_rating!
    transaction do
      lock!
      ranked = rungs.includes(:user).to_a.sort_by { |r| [ -r.user.rating_for(sport).mu, r.position ] }
      ranked.each_with_index { |rung, i| rung.update_columns(position: i + 1) }
    end
  end

  # Open challenges are called off; nobody below loses a place for it.
  def leave!(user)
    transaction do
      lock!
      rung = rungs.find_by(user: user)
      next false unless rung

      # A game already played stands: its match confirms or voids on its own
      # clock, and only the ladder lets go of it.
      open_challenges.involving(user).status_played.update_all(ladder_settled_at: Time.current)
      open_challenges.involving(user).where(status: [ :pending, :accepted ]).find_each do |challenge|
        challenge.update!(status: :cancelled, ladder_settled_at: Time.current)
        Notification.create_safely(challenge.opponent_for(user), :challenge_cancelled, {
          challenge_id: challenge.id, actor_full_name: user.full_name, sport_name: sport.name(:en)
        })
      end
      rung.destroy!
      rungs.where("position > ?", rung.position).update_all("position = position - 1")
      true
    end
  end

  # Going away for `days` (1 to MAX_AWAY in days) or coming back (0). Not
  # while a ladder challenge is open: away is not a way to dodge one. Returns
  # the error to show, or nil. The API's PATCH /ladders/:id/rung and the site
  # both call it.
  def set_away(user, days)
    rung = rungs.find_by!(user: user)
    days = days.to_i
    max  = (MAX_AWAY / 1.day).to_i

    with_lock do
      if days.zero?
        rung.update!(away_until: nil) && nil
      elsif !days.between?(1, max)
        I18n.t("errors.ladder_away_days", days: max)
      elsif busy_user_ids.include?(user.id)
        I18n.t("errors.ladder_busy")
      else
        rung.update!(away_until: days.days.from_now) && nil
      end
    end
  end

  # Challenges that still hold their two players: unanswered, agreed and not
  # yet stale, or played with the result not yet settled.
  def open_challenges
    challenges.where(ladder_settled_at: nil).where(<<~SQL, pending: Challenge.statuses[:pending], accepted: Challenge.statuses[:accepted], played: Challenge.statuses[:played], since: PLAY_WITHIN.ago, unsettled: [ Match.statuses[:reported], Match.statuses[:disputed] ])
      challenges.status = :pending
      OR (challenges.status = :accepted AND challenges.accepted_at >= :since)
      OR (challenges.status = :played AND EXISTS (
            SELECT 1 FROM matches WHERE matches.challenge_id = challenges.id AND matches.status IN (:unsettled)))
    SQL
  end

  def busy_user_ids
    open_challenges.pluck(:challenger_id, :opponent_id).flatten.to_set
  end

  # Why `challenger` may not challenge `opponent` here, as an error key, or nil.
  def refusal(challenger, opponent, busy: busy_user_ids)
    return :ladder_closed unless active?

    mine   = rungs.find_by(user: challenger)
    theirs = rungs.find_by(user: opponent)
    return :ladder_not_on_it unless mine
    return :ladder_opponent_not_on_it unless theirs

    hidden = challenger.hidden_user_ids
    return :ladder_opponent_not_on_it if hidden.include?(opponent.id)
    return :ladder_out_of_reach unless reachable?(mine.position, theirs.position, skip: skipped_positions(challenger))
    return :ladder_away if theirs.away?
    return :ladder_busy if busy.include?(challenger.id) || busy.include?(opponent.id)

    nil
  end

  # Places held by players who blocked you, or who are gone, do not count
  # against the reach: blocking everybody below must not be a way to keep a
  # place, so you climb past them instead. Players you blocked yourself still
  # count — otherwise blocking everybody above was a way to reach the top.
  def reachable?(from, to, skip: [])
    to < from && from - to - skip.count { |p| p > to && p < from } <= reach
  end

  # The places #reachable? passes over for `challenger` (User#ladder_passed_ids).
  def skipped_positions(challenger)
    rungs.where(user_id: challenger.ladder_passed_ids).pluck(:position)
  end

  # Once per challenge, whichever way it ended.
  def settle(challenge)
    outcome = outcome_of(challenge)
    return if outcome.nil?

    moved = transaction do
      lock!
      challenge.reload
      next nil if challenge.ladder_settled_at

      challenge.update_columns(ladder_settled_at: Time.current)
      next nil unless %i[won walkover].include?(outcome)

      climber  = rungs.find_by(user_id: challenge.challenger_id)
      defender = rungs.find_by(user_id: challenge.opponent_id)
      next nil unless climber && defender && climber.position > defender.position

      to = defender.position
      rungs.where(position: to...climber.position).update_all("position = position + 1")
      climber.update!(position: to)
      [ climber, defender.reload ]
    end
    tell_moved(challenge, outcome, *moved) if moved
  end

  private

  # :won / :walkover move the challenger up; :stays settles with no move; nil
  # means the challenge has not ended yet.
  def outcome_of(challenge)
    case challenge.status
    when "declined", "expired" then :walkover
    when "cancelled"
      challenge.cancelled_by_id == challenge.opponent_id ? :walkover : :stays
    when "no_show"
      challenge.no_show_user_id == challenge.opponent_id ? :walkover : :stays
    when "played"
      match = challenge.match
      return nil unless match&.status_confirmed?
      # Played long after it stopped holding anybody: a result, not a climb.
      return :stays if challenge.accepted_at && match.played_at > challenge.accepted_at + PLAY_WITHIN
      match.winner_id == challenge.challenger_id ? :won : :stays
    end
  end

  def tell_moved(challenge, outcome, climber, defender)
    base = { ladder_id: id, ladder_name: name, challenge_id: challenge.id }
    Notification.create_safely(climber.user, :ladder_moved,
                               base.merge(result: outcome.to_s, position: climber.position))
    Notification.create_safely(defender.user, :ladder_moved,
                               base.merge(result: outcome == :won ? "lost" : "walkover_lost", position: defender.position))
  end
end
