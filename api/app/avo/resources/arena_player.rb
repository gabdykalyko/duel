class Avo::Resources::ArenaPlayer < Avo::BaseResource
  self.model_class = ::Arena::Player
  self.includes = [ :user, :arena ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :arena, as: :belongs_to
    field :user, as: :belongs_to
    field :points, as: :number, readonly: true
    field :wins, as: :number, readonly: true
    field :losses, as: :number, readonly: true
    field :paused, as: :boolean, readonly: true
    field :final_place, as: :number, readonly: true
  end
end
