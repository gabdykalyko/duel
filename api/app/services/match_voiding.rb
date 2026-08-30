# Writes a match off. Used when a dispute lapses and when the two players
# dispute a second time.
#
# The rating is never touched — RatingRecalculator only ever runs on a confirmed
# match. The challenge goes back to `accepted` and lets go of the match, so the
# pair can report the game again; the unique index allows that only because the
# voided match releases its challenge_id.
class MatchVoiding
  def self.call(match)
    new(match).call
  end

  def initialize(match)
    @match = match
  end

  def call
    challenge_id = @match.challenge_id

    Match.transaction do
      @match.update!(status: :voided, challenge_id: nil)
      # Loaded fresh on purpose: `match.challenge` sets the inverse has_one, and
      # saving that challenge would autosave the match and put the foreign key
      # straight back.
      Challenge.find_by(id: challenge_id)&.update!(status: :accepted)
    end

    notify(challenge_id)
    true
  end

  private

  def notify(challenge_id)
    [ @match.player1, @match.player2 ].each do |player|
      Notification.create_safely(player, :match_voided, {
        match_id: @match.id,
        challenge_id: challenge_id
      })
    end
  end
end
