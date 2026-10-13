# A player in a season. Moving one to another division by hand is fine until
# the season starts; after that the pairings are already made.
class Avo::Resources::LeagueEntry < Avo::BaseResource
  self.model_class = ::League::Entry
  self.includes = [ :user, :division ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :season, as: :belongs_to, use_resource: Avo::Resources::LeagueSeason
    field :user, as: :belongs_to
    field :division, as: :belongs_to, use_resource: Avo::Resources::LeagueDivision
    field :final_place, as: :number, readonly: true
  end
end
