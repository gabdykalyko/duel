class Avo::Resources::Court < Avo::BaseResource
  self.title = :name
  self.includes = []
  self.default_sort_column = :name
  self.default_sort_direction = :asc

  # Almaty's administrative districts. A free-text field here would give us
  # "Бостандыкский", "бостандыкский" and "Бостандык" for one district, which is
  # exactly the mess the courts table exists to end.
  DISTRICTS = [
    "Алатауский", "Алмалинский", "Ауэзовский", "Бостандыкский",
    "Жетысуский", "Медеуский", "Наурызбайский", "Турксибский"
  ].freeze

  self.search = {
    query: -> { query.where("name ILIKE :q OR address ILIKE :q", q: "%#{params[:q]}%") }
  }

  def fields
    field :id, as: :id, hide_on: [ :index ]

    field :name, as: :text, required: true,
          help: "Как его называют игроки — это попадёт в вызов"
    field :city, as: :text, required: true, default: -> { "Алматы" }
    field :district, as: :select, options: DISTRICTS, include_blank: "—"

    field :coordinates, as: :text, hide_on: [ :index ],
          help: "Широта и долгота через запятую, как копирует 2ГИС: 43.2389, 76.8897. Без них корт не попадёт в «Рядом со мной»"
    field :address, as: :text, hide_on: [ :index ],
          help: "Улица и дом, как в 2ГИС"
    field :phone, as: :text, hide_on: [ :index ]
    field :url, as: :text, hide_on: [ :index ]

    field :active, as: :boolean,
          help: "Снимите галочку, если корт закрылся — он исчезнет из подсказок, но останется в старых вызовах"

    field :label, as: :text, only_on: [ :index ], sortable: false do
      record.label
    end
  end
end
