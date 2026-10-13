# "News from the courts". Write it, check it, then "Отправить" — once, and not
# within a week of the last one.
class Avo::Resources::Announcement < Avo::BaseResource
  self.title = :body_ru

  def fields
    field :id, as: :id, hide_on: [ :index ]
    field :body_ru, as: :textarea, name: "Текст (ru)", help: "До 280 знаков. Коротко, как сообщение другу: что случилось и что с этим делать"
    field :body_kk, as: :textarea, name: "Текст (kk)", help: "Если пусто, казахскоязычные получат русский текст"
    field :body_en, as: :textarea, name: "Текст (en)", hide_on: [ :index ]
    field :city, as: :select, options: { "Все города" => "" }.merge(Cities::ALL.index_by(&:itself)), name: "Город", help: "Пусто — всем"
    field :link, as: :text, name: "Ссылка в приложении", help: "Куда ведёт уведомление, например /league или /games. Пусто — никуда"
    field :sent_at, as: :date_time, readonly: true, name: "Отправлено"
    field :recipients_count, as: :number, readonly: true, name: "Получателей"
  end

  def actions
    action Avo::Actions::SendAnnouncement
  end
end
