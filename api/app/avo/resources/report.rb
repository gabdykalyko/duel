class Avo::Resources::Report < Avo::BaseResource
  self.title = :id
  self.includes = [ :reporter, :reported ]
  # Open ones first, newest first inside that — the queue is the point of this
  # table. No default_sort_column: it would append its own ORDER BY on top.
  self.index_query = -> { query.open_first }

  REASON_LABELS = {
    "no_show"      => "Не пришёл на игру",
    "wrong_score"  => "Неверный счёт",
    "harassment"   => "Оскорбления, домогательства",
    "fake_profile" => "Не тот человек, фейковый профиль",
    "spam"         => "Спам, реклама",
    "other"        => "Другое"
  }.freeze

  def fields
    field :id, as: :id, hide_on: [ :index ]

    field :created_at, as: :date_time, sortable: true, readonly: true

    field :reporter, as: :belongs_to, readonly: true,
          help: "Кто пожаловался. Тот, на кого жалуются, об этом не узнаёт."
    field :reported, as: :belongs_to, readonly: true

    field :reason, as: :select, enum: ::Report.reasons, readonly: true
    field :reason_label, as: :text, only_on: [ :index ], sortable: false do
      REASON_LABELS[record.reason] || record.reason
    end

    field :details, as: :textarea, readonly: true, hide_on: [ :index ]

    field :status, as: :select, enum: ::Report.statuses,
          help: "«Reviewed» — разобрались, «dismissed» — жалоба не подтвердилась. " \
                "Пока статус «open», этот же игрок не может пожаловаться на того же человека второй раз."
    field :moderator_note, as: :textarea, hide_on: [ :index ],
          help: "Для себя: что выяснилось и что сделали"
    field :reviewed_at, as: :date_time, readonly: true, hide_on: [ :index ]
  end
end
