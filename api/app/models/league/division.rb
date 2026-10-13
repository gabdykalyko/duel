module League
  class Division < ApplicationRecord
    belongs_to :season, class_name: "League::Season"
    has_many :entries, class_name: "League::Entry", dependent: :nullify
    has_many :challenges, foreign_key: :league_division_id, dependent: :nullify, inverse_of: :league_division

    validates :name, presence: true
  end
end
