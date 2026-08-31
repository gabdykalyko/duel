class Avo::Resources::Court < Avo::BaseResource
  self.title = :name
  self.includes = []

  def fields
    field :id, as: :id
    field :name, as: :text, required: true
    field :city, as: :text, required: true
    field :district, as: :text
    field :address, as: :text
    field :phone, as: :text
    field :url, as: :text
    field :active, as: :boolean
  end
end
