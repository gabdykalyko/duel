class MatchAutoConfirmJob < ApplicationJob
  queue_as :default

  def perform(match_id)
    match = Match.find_by(id: match_id)
    return unless match&.status_reported?

    match.update!(status: :confirmed, confirmed_at: Time.current)
    RatingRecalculationJob.perform_later(match.id)
  end
end
