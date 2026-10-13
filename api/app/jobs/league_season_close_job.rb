# Closes a season once its last day plus League::Season::CLOSE_AFTER has
# passed. Scheduled when the season starts; OverdueSweepJob runs it for any
# season whose job was lost. finish! re-checks everything under a lock.
class LeagueSeasonCloseJob < ApplicationJob
  queue_as :default

  def perform(season_id)
    League::Season.find_by(id: season_id)&.finish!
  end
end
