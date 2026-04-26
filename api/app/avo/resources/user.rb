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
    field :phone, as: :text
    field :admin, as: :boolean
    field :photo, as: :file
    field :ratings, as: :has_many
    field :sports, as: :has_many, through: :ratings
  end
end
