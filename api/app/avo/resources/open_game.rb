class Avo::Resources::OpenGame < Avo::BaseResource
  self.title = :location
  self.includes = [ :user, :sport, :court ]

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :starts_at, as: :date_time, sortable: true
    field :user, as: :belongs_to,
          help: "Автор заявки"
    field :sport, as: :belongs_to
    field :city, as: :text
    field :location, as: :text
    field :court, as: :belongs_to, hide_on: [ :index ]
    field :note, as: :textarea,
          help: "Свободный текст автора: цена корта, покрытие и т. п. Удалите заявку, если это реклама."
    field :status, as: :select, enum: ::OpenGame.statuses
    field :challenges, as: :has_many
    field :created_at, as: :date_time, readonly: true, hide_on: [ :index ]
  end
end
