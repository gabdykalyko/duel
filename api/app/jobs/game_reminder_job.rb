# "Tomorrow at 19:00 — Damir, Gorky Park" to both players, and again two hours
# before. Scheduled when a challenge is accepted; OverdueSweepJob sends any
# whose job was lost. Idempotent: the row lock and the reminded_*_at column
# make a second run a no-op.
class GameReminderJob < ApplicationJob
  queue_as :default

  def perform(challenge_id, kind)
    challenge = Challenge.find_by(id: challenge_id)
    return unless challenge

    sent = Challenge.transaction do
      challenge.lock!
      next false unless challenge.reminder_due?(kind)

      challenge.update!(Challenge::REMINDERS.fetch(kind)[:column] => Time.current)
      true
    end
    return unless sent

    [ challenge.challenger, challenge.opponent ].each do |player|
      other = challenge.opponent_for(player)
      Notification.create_safely(player, :game_reminder, {
        challenge_id:    challenge.id,
        actor_full_name: other.full_name,
        scheduled_for:   challenge.scheduled_for.iso8601,
        location:        challenge.location,
        reminder:        kind,
        confirmed:       challenge.confirmed_by?(player)
      })
    end
  end

  # Both reminders for a freshly agreed game; each job re-checks its own window.
  def self.schedule_for(challenge)
    return if challenge.scheduled_for.blank?

    Challenge::REMINDERS.each do |kind, window|
      at = challenge.scheduled_for - window[:before]
      set(wait_until: at).perform_later(challenge.id, kind) if at > Time.current
    end
  end
end
