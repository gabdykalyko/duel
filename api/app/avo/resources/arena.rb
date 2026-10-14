# A weekend arena. Create it with a host — the person at the venue who will
# start it, enter the scores and close it from the app; players check in from
# the app on the day.
class Avo::Resources::Arena < Avo::BaseResource
  self.title = :name
  self.includes = [ :sport, :host ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :name, as: :text, help: "Как увидят игроки, например «Арена субботы»"
    field :sport, as: :belongs_to
    field :host, as: :belongs_to, use_resource: Avo::Resources::User, help: "Ведёт арену из приложения: запуск, счёт, закрытие"
    field :city, as: :select, options: Cities::ALL.index_by(&:itself)
    field :court, as: :belongs_to, help: "Корт из справочника — тогда место заполнится само"
    field :location, as: :text, help: "Где, как увидят игроки"
    field :starts_at, as: :date_time
    field :ends_at, as: :date_time, help: "После этого новых пар нет; через 3 часа арена закроется сама"
    field :courts_count, as: :number, help: "Сколько кортов отдано арене, 1–20"
    field :status, as: :select, enum: ::Arena.statuses, readonly: true
    field :players, as: :has_many, use_resource: Avo::Resources::ArenaPlayer
    field :games, as: :has_many, use_resource: Avo::Resources::ArenaGame
  end
end
