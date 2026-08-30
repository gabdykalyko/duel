class ChallengeExpiryJob < ApplicationJob
  queue_as :default

  # Scheduled when the challenge is created, the same way MatchAutoConfirmJob is
  # scheduled when a match is reported. Only a challenge still waiting for an
  # answer expires — accepting, declining or cancelling it first wins.
  def perform(challenge_id)
    challenge = Challenge.find_by(id: challenge_id)
    return unless challenge

    Challenge.transaction do
      challenge.lock!
      next unless challenge.status_pending?
      challenge.update!(status: :expired)
    end
  end
end
