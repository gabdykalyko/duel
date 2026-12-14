class Avo::Resources::User < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :email, as: :text
    field :first_name, as: :text
    field :last_name, as: :text
    field :locale, as: :text
    field :city, as: :text
    field :district, as: :text
    field :gender, as: :select, enum: ::User.genders
    field :dob, as: :date
    field :bio, as: :textarea
    field :telegram_username, as: :text, readonly: true, name: "Telegram"
    field :telegram_id, as: :number, readonly: true, name: "Telegram id"
    field :phone, as: :text
    field :admin, as: :boolean
    field :suspended_at, as: :date_time, readonly: true, name: "Заблокирован"
    field :suspension_reason, as: :textarea, readonly: true, name: "Причина блокировки"
    field :deleted_at, as: :date_time, readonly: true, name: "Удалил аккаунт"
    field :photo, as: :file
    field :reports_received, as: :has_many, name: "Жалобы на игрока", use_resource: Avo::Resources::Report
    field :reports_made, as: :has_many, name: "Жалобы от игрока", use_resource: Avo::Resources::Report
    field :ratings, as: :has_many
    field :sports, as: :has_many, through: :ratings
  end

  def actions
    action Avo::Actions::SuspendUser
    action Avo::Actions::UnsuspendUser
  end
end
