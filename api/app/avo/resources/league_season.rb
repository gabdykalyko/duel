# The operator runs a season from here: create it (players can sign up at once),
# "Разбить на дивизионы" when sign-up is done, check the divisions, then
# "Запустить сезон". It closes on its own CLOSE_AFTER the last day.
class Avo::Resources::LeagueSeason < Avo::BaseResource
  self.model_class = ::League::Season
  self.title = :name
  self.includes = [ :sport ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :name, as: :text, help: "Как увидят игроки, например «Осень 2026»"
    field :sport, as: :belongs_to
    field :city, as: :select, options: Cities::ALL.index_by(&:itself)
    field :starts_at, as: :date_time, help: "Запись открыта до запуска; запуск — действием «Запустить сезон»"
    field :ends_at, as: :date_time, help: "Последний день, чтобы сыграть. Сезон закроется через 72 часа после него"
    field :division_size, as: :number, help: "Игроков в дивизионе, 3–8. Каждый играет с каждым: при 5 это 4 матча"
    field :status, as: :select, enum: ::League::Season.statuses, readonly: true
    field :finished_at, as: :date_time, readonly: true, hide_on: [ :index ]
    field :entries, as: :has_many, use_resource: Avo::Resources::LeagueEntry
    field :divisions, as: :has_many, use_resource: Avo::Resources::LeagueDivision
  end

  def actions
    action Avo::Actions::SplitLeagueSeason
    action Avo::Actions::StartLeagueSeason
    action Avo::Actions::FinishLeagueSeason
  end
end
