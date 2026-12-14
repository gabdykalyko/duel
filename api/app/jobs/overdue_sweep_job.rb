# The floor under every scheduled job.
#
# A match waits 48 hours to auto-confirm, a dispute a week, a challenge up to
# two weeks — and until then the job that will do it sits in the queue
# (Solid Queue's tables; Redis until December 2026). Anything that loses the
# queue loses them all, silently: a restore from an older backup, a job that
# failed for good, the jobs that were in Redis on the day it was removed. Nothing errors. The loop simply stops — a reported match
# never confirms, so the rating never moves; a pending challenge never expires,
# so it sits in the inbox forever; a disputed match never voids, so the
# challenge stays blocked.
#
# This finds whatever is overdue and hands it to the same jobs. All three are
# idempotent, take a row lock and re-check their own deadline, so a sweep when
# nothing is overdue does nothing, and two sweeps at once are one sweep.
#
# Runs every hour (config/recurring.yml); `bin/rails duel:sweep` runs it by
# hand. Hourly is far more often than any of these deadlines needs.
class OverdueSweepJob < ApplicationJob
  queue_as :default

  def perform
    swept = { matches_to_confirm: 0, challenges_to_expire: 0, disputes_to_void: 0, reminders: 0, seasons_to_close: 0, arenas_to_close: 0 }

    Match.past_auto_confirm.find_each do |match|
      MatchAutoConfirmJob.perform_later(match.id)
      swept[:matches_to_confirm] += 1
    end

    Challenge.past_expiry.find_each do |challenge|
      ChallengeExpiryJob.perform_later(challenge.id)
      swept[:challenges_to_expire] += 1
    end

    Match.past_dispute_void.find_each do |match|
      MatchDisputeExpiryJob.perform_later(match.id)
      swept[:disputes_to_void] += 1
    end

    Challenge::REMINDERS.each_key do |kind|
      Challenge.due_reminder(kind).find_each do |challenge|
        GameReminderJob.perform_later(challenge.id, kind)
        swept[:reminders] += 1
      end
    end

    League::Season.due_to_close.find_each do |season|
      LeagueSeasonCloseJob.perform_later(season.id)
      swept[:seasons_to_close] += 1
    end

    Arena.due_to_close.find_each do |arena|
      ArenaCloseJob.perform_later(arena.id)
      swept[:arenas_to_close] += 1
    end

    # Sign-ins are dead ten minutes after they start; the rows only say who
    # pressed what and when, so they go a day after that.
    swept[:telegram_logins_deleted] = TelegramLogin.stale.delete_all

    Rails.logger.info("[sweep] #{swept.to_json}") if swept.values.sum.positive?
    swept
  end
end
