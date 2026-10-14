# Somebody checked in at an arena: their points so far and their place in the
# queue (`waiting_since`, nil while on a court). Paused players are skipped by
# the pairing and keep their points.
class Arena::Player < ApplicationRecord
  self.table_name = "arena_players"

  belongs_to :arena
  belongs_to :user

  validates :user_id, uniqueness: { scope: :arena_id }

  def on_fire? = streak >= Arena::FIRE_AFTER

  def state
    return "paused" if paused
    waiting_since ? "waiting" : "playing"
  end
end
