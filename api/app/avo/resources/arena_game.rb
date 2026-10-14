class Avo::Resources::ArenaGame < Avo::BaseResource
  self.model_class = ::Arena::Game
  self.includes = [ :player1, :player2, :arena ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :arena, as: :belongs_to
    field :court_number, as: :number, readonly: true
    field :player1, as: :belongs_to, use_resource: Avo::Resources::User, readonly: true
    field :player2, as: :belongs_to, use_resource: Avo::Resources::User, readonly: true
    field :winner, as: :belongs_to, use_resource: Avo::Resources::User, readonly: true
    field :status, as: :select, enum: ::Arena::Game.statuses, readonly: true
  end
end
