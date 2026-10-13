# A player signed up for a season. Joining and leaving are open until the
# season starts; after that the entry is the player's place in a division.
module League
  class Entry < ApplicationRecord
    belongs_to :season, class_name: "League::Season"
    belongs_to :user
    belongs_to :division, class_name: "League::Division", optional: true

    validates :user_id, uniqueness: { scope: :season_id }
    validate :registration_is_open, on: :create

    private

    def registration_is_open
      errors.add(:season, :registration_closed) unless season&.status_registration?
    end
  end
end
