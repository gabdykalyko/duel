class MatchDisputeExpiryJob < ApplicationJob
  queue_as :default

  # Scheduled when a match is disputed. If the two of them never resolved it,
  # the match is written off: nobody's rating moves, and the challenge is freed
  # so they can report it again if they ever agree.
  def perform(match_id)
    match = Match.find_by(id: match_id)
    return unless match

    Match.transaction do
      match.lock!
      next unless match.status_disputed?
      # A correction sends the match back to `reported` and schedules a fresh
      # job; this one may be the stale leftover of an earlier round.
      next if match.void_at && Time.current < match.void_at

      MatchVoiding.call(match)
    end
  end
end
