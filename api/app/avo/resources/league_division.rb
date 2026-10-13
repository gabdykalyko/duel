class Avo::Resources::LeagueDivision < Avo::BaseResource
  self.model_class = ::League::Division
  self.title = :name

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :season, as: :belongs_to, use_resource: Avo::Resources::LeagueSeason
    field :name, as: :text
    field :position, as: :number
    field :entries, as: :has_many, use_resource: Avo::Resources::LeagueEntry
  end
end
