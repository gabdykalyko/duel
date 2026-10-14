# A player's place on a ladder. Positions are moved by challenges and by
# "Расставить по рейтингу"; editing one by hand can leave two players on one place.
class Avo::Resources::LadderRung < Avo::BaseResource
  self.model_class = ::Ladder::Rung
  self.includes = [ :user, :ladder ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :ladder, as: :belongs_to
    field :user, as: :belongs_to
    field :position, as: :number, readonly: true
    field :away_until, as: :date_time, readonly: true
  end
end
