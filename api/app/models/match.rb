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
  enum :rating_outcome, { pending: 0, applied: 1, skipped_gap: 2, friendly: 3 }, prefix: true

  AUTO_CONFIRM_AFTER = 48.hours

  # How long a dispute may stand before the match is written off. Most disputes
  # are a misremembered score and end with the one correction the reporter gets;
  # a real disagreement ends here, without anyone having to arbitrate it.
  DISPUTE_VOID_AFTER = 7.days

  validates :played_at, :reported_at, presence: true
  validate :score_data_has_content
  validate :sets_are_well_formed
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

    valid = sets.is_a?(Array) && sets.any? && sets.all? { |set|
      set.is_a?(Array) && set.size == 2 && set.all? { |games| games.is_a?(Integer) && games >= 0 }
    }
    errors.add(:score_data, :invalid_sets) unless valid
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
