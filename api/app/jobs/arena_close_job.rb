# Closes an arena its host forgot, Arena::CLOSE_AFTER its end. Scheduled when
# it starts; OverdueSweepJob runs it for any arena whose job was lost. finish!
# re-checks everything under a lock.
class ArenaCloseJob < ApplicationJob
  queue_as :default

  def perform(arena_id)
    Arena.find_by(id: arena_id)&.finish!
  end
end
