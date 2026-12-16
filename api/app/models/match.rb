class Match < ApplicationRecord
  belongs_to :challenge, optional: true
  belongs_to :sport
  belongs_to :player1, class_name: "User"
  belongs_to :player2, class_name: "User"
  belongs_to :winner,  class_name: "User"
  belongs_to :reporter, class_name: "User"

  # voided: the two of them never agreed, so the match counts for nobody. It is
  # a real outcome, not an error — far better than a result hanging forever.
  enum :status, { reported: 0, confirmed: 1, disputed: 2, voided: 3 }, prefix: true

  # Whether the Glicko-2 recalculation actually moved the ratings. `skipped_gap`
  # means the match counted as played but the +400 mu cap left ratings alone —
  # clients need to say so rather than show a confirmed match with a frozen score.
  # `friendly`: agreed as a game that moves no rating (Challenge#rated false).
  # `skipped_repeat`: the same pair had moved each other's ratings
  # RatingRecalculator::MAX_RATED_PER_PAIR times in its window already.
  enum :rating_outcome, { pending: 0, applied: 1, skipped_gap: 2, friendly: 3, skipped_repeat: 4 }, prefix: true

  AUTO_CONFIRM_AFTER = 48.hours

  # How long a dispute may stand before the match is written off. Most disputes
  # are a misremembered score and end with the one correction the reporter gets;
  # a real disagreement ends here, without anyone having to arbitrate it.
  DISPUTE_VOID_AFTER = 7.days

  # A tennis score: one to five sets of 0–99 games (the arena's Arena.read_sets
  # and the site's form allow the same).
  MAX_SETS = 5
  MAX_GAMES = 99
  # Anything else a sport keeps in score_data, as JSON.
  MAX_SCORE_BYTES = 1_000
  # Clocks differ a little between a phone and the server.
  CLOCK_SKEW = 5.minutes

  validates :played_at, :reported_at, presence: true
  before_validation :orient_sets_to_winner
  validate :score_data_has_content
  # Checked when they are written, so confirming a result recorded before these
  # rules never fails on them.
  validate :score_data_is_small, if: :will_save_change_to_score_data?
  validate :sets_are_well_formed, if: :will_save_change_to_score_data?
  validate :played_at_is_plausible, if: :will_save_change_to_played_at?
  validate :winner_is_a_player
  validate :players_differ
  validate :reporter_is_a_player

  scope :involving, ->(user) {
    where("player1_id = :id OR player2_id = :id", id: user.id)
  }

  # The two deadlines, as queries. A scheduled job normally reaches each match
  # first; these are how OverdueSweepJob finds the ones whose job never ran.
  scope :past_auto_confirm, -> { status_reported.where(reported_at: ..AUTO_CONFIRM_AFTER.ago) }
  scope :past_dispute_void, -> { status_disputed.where(disputed_at: ..DISPUTE_VOID_AFTER.ago) }

  def loser
    winner_id == player1_id ? player2 : player1
  end

  def opponent_of(user)
    user.id == player1_id ? player2 : player1
  end

  def auto_confirm_at
    reported_at + AUTO_CONFIRM_AFTER
  end

  def void_at
    disputed_at && disputed_at + DISPUTE_VOID_AFTER
  end

  # The reporter gets exactly one chance to fix the score. After that a second
  # dispute means the two of them genuinely disagree, and no amount of
  # resubmitting will settle it.
  def correctable_by?(user)
    status_disputed? && corrected_at.nil? && reporter_id == user.id
  end

  has_many :feedbacks, class_name: "MatchFeedback", dependent: :delete_all

  # What the two players do with a result, from the API (/matches/…) or the
  # site's «Игры». Each raises ActionRefused when it is not this player's to
  # do, or not now.

  # Recording the score of an agreed game; returned unsaved with its errors.
  # `attrs`: winner_id, score_data and, optionally, played_at.
  def self.report(challenge, reporter, attrs)
    raise ActionRefused, :invalid_state unless challenge.status_accepted?

    match = new(
      challenge:    challenge,
      sport:        challenge.sport,
      player1:      challenge.challenger,
      player2:      challenge.opponent,
      winner_id:    attrs[:winner_id],
      reporter:     reporter,
      played_at:    attrs[:played_at] || Time.current,
      reported_at:  Time.current,
      score_data:   attrs[:score_data]&.to_h,
      status:       :reported,
      # Known from the start, so both clients can say so before it confirms.
      rating_outcome: challenge.rated ? :pending : :friendly
    )
    return match unless match.save

    challenge.update!(status: :played)
    MatchAutoConfirmJob.set(wait_until: match.auto_confirm_at).perform_later(match.id)
    other = match.opponent_of(reporter)
    Notification.create_safely(other, :match_reported, {
      match_id: match.id,
      challenge_id: challenge.id,
      actor_full_name: reporter.full_name || reporter.email,
      you_won: match.winner_id == other.id
    })
    match
  end

  def confirm_by!(user)
    raise ActionRefused, :forbidden if reporter_id == user.id
    raise ActionRefused, :invalid_state unless claim_transition!(status: :confirmed, confirmed_at: Time.current)

    RatingRecalculationJob.perform_later(id)
    tell(reporter, :match_confirmed, user, you_won: winner_id == reporter_id)
  end

  # A second dispute means the reporter already had their correction and the
  # two of them still disagree. Nothing more to try: write the match off.
  def dispute_by!(user)
    raise ActionRefused, :forbidden if reporter_id == user.id

    already_corrected = corrected_at.present?
    raise ActionRefused, :invalid_state unless claim_transition!(status: :disputed, disputed_at: Time.current)

    if already_corrected
      MatchVoiding.call(self)
    else
      MatchDisputeExpiryJob.set(wait_until: void_at).perform_later(id)
      tell(reporter, :match_disputed, user)
    end
    reload
  end

  # The reporter's one chance to fix the score. Sends the match back to
  # `reported` with a fresh 48h clock, so the opponent answers the corrected
  # version rather than the original. False with errors when it does not save.
  def correct_by(user, attrs)
    raise ActionRefused, :forbidden unless correctable_by?(user)

    corrected = Match.transaction do
      lock!
      next false unless correctable_by?(user)

      assign_attributes(
        winner_id:    attrs[:winner_id] || winner_id,
        score_data:   attrs[:score_data]&.to_h || score_data,
        played_at:    attrs[:played_at] || played_at,
        status:       :reported,
        reported_at:  Time.current,
        corrected_at: Time.current,
        disputed_at:  nil
      )
      save
    end
    return false unless corrected

    MatchAutoConfirmJob.set(wait_until: auto_confirm_at).perform_later(id)
    tell(opponent_of(user), :match_corrected, user)
    reload
    true
  end

  # "Would you play them again?" — private to the one answering; can be changed.
  def answer_again!(user, again)
    raise ActionRefused, :invalid_state unless status_confirmed?
    raise ActionRefused, :invalid_state if again.nil?

    feedbacks.find_or_initialize_by(user: user).update!(again: again)
    reload
  end

  # A link to this result for WhatsApp or Telegram, made by one of the two
  # players and carrying their own rating change. Asking again returns the
  # same share.
  def share_for(user)
    raise ActionRefused, :invalid_state unless status_confirmed?

    MatchShare.find_or_create_by!(match: self, user: user)
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def sets
    score_data.is_a?(Hash) ? score_data["sets"] : nil
  end

  # How far the match moved a player's rating, in the points clients display.
  # Nil while the rating was still provisional going in: the score was hidden
  # then, and a 170-point swing off a guess is not news worth showing.
  def rating_delta(slot)
    change = rating_changes[slot.to_s]
    return nil if change.blank?
    return nil if change["matches_played_before"].to_i < Rating::PROVISIONAL_AFTER

    Ntrp.scale_delta(change["mu_after"] - change["mu_before"])
  end

  private

  # Leaves `reported` exactly once, so two racing requests — or a confirm that
  # lands at the same moment as MatchAutoConfirmJob — cannot both fire the
  # notification and queue a recalculation.
  def claim_transition!(attributes)
    Match.transaction do
      lock!
      next false unless status_reported?
      update!(attributes)
      true
    end
  end

  def tell(recipient, kind, actor, extra = {})
    Notification.create_safely(recipient, kind, {
      match_id: id,
      challenge_id: challenge_id,
      actor_full_name: actor.full_name || actor.email
    }.merge(extra))
    self
  end

  # `presence: true` passed anything with a key, so `{"sets" => []}` — which the
  # web form produces when every set row is left blank — used to save a match
  # with no score at all.
  def score_data_has_content
    return errors.add(:score_data, :blank) unless score_data.is_a?(Hash)
    errors.add(:score_data, :blank) if score_data.values.all?(&:blank?)
  end

  # Tennis is the only sport with a score shape so far. Other sports can add
  # their own key to score_data without tripping this.
  def sets_are_well_formed
    return if sets.nil?

    errors.add(:score_data, :invalid_sets) unless well_formed_sets?
  end

  def well_formed_sets?
    sets.is_a?(Array) && sets.size.between?(1, MAX_SETS) && sets.all? { |set|
      set.is_a?(Array) && set.size == 2 && set.all? { |games| games.is_a?(Integer) && games.between?(0, MAX_GAMES) }
    }
  end

  def score_data_is_small
    errors.add(:score_data, :score_too_large) if score_data.is_a?(Hash) && score_data.to_json.bytesize > MAX_SCORE_BYTES
  end

  # Sets are stored from player1's side (the challenger's): the standings,
  # the recap and both cards read them so. The forms do not say which column
  # is whose, and a player who won often types their own games first; a score
  # in which the declared winner lost more sets was read from the winner's
  # side, so it is turned around. A winner and a score never contradict each
  # other afterwards. An even count of sets (a retirement at one set all) is
  # left as typed.
  def orient_sets_to_winner
    return unless sets && well_formed_sets? && [ player1_id, player2_id ].include?(winner_id)

    won1 = sets.count { |a, b| a > b }
    won2 = sets.count { |a, b| b > a }
    winner_behind = winner_id == player1_id ? won1 < won2 : won2 < won1
    self.score_data = score_data.merge("sets" => sets.map(&:reverse)) if winner_behind
  end

  # Not in the future, and not before the challenge it settles was sent: a
  # date from far off moved what a ladder counted (Ladder#outcome_of).
  def played_at_is_plausible
    return if played_at.nil?

    errors.add(:played_at, :must_not_be_in_the_future) if played_at > Time.current + CLOCK_SKEW
    sent = challenge&.proposed_at
    errors.add(:played_at, :before_the_challenge) if sent && played_at < sent.beginning_of_day
  end

  def winner_is_a_player
    return if [ player1_id, player2_id ].include?(winner_id)
    errors.add(:winner, :must_be_a_player)
  end

  def players_differ
    errors.add(:player2, :must_differ_from_player1) if player1_id == player2_id
  end

  def reporter_is_a_player
    return if [ player1_id, player2_id ].include?(reporter_id)
    errors.add(:reporter, :must_be_a_player)
  end
end
