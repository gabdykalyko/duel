class MatchAutoConfirmJob < ApplicationJob
  queue_as :default

  def perform(match_id)
    match = Match.find_by(id: match_id)
    return unless match

    # The player may have confirmed a moment ago; claim the transition under a
    # row lock so only one of the two paths queues the recalculation.
    claimed = Match.transaction do
      match.lock!
      next false unless match.status_reported?
      match.update!(status: :confirmed, confirmed_at: Time.current)
      true
    end
    return unless claimed

    RatingRecalculationJob.perform_later(match.id)
  end
end
