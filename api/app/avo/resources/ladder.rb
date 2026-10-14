# A club ladder. Create it, players join from the app at the bottom; for a club
# that already knows its order, "Расставить по рейтингу" sorts whoever is on it.
class Avo::Resources::Ladder < Avo::BaseResource
  self.title = :name
  self.includes = [ :sport ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :name, as: :text, help: "Как увидят игроки, например «Лестница TC Almaty»"
    field :sport, as: :belongs_to
    field :city, as: :select, options: Cities::ALL.index_by(&:itself)
    field :reach, as: :number, help: "На сколько мест вверх можно вызвать, 1–10"
    field :active, as: :boolean, help: "Выключите, чтобы закрыть: новые вызовы станут невозможны"
    field :rungs, as: :has_many, use_resource: Avo::Resources::LadderRung
  end

  def actions
    action Avo::Actions::SeedLadderByRating
  end
end
