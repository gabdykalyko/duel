class Avo::Resources::JwtDenylist < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :jti, as: :text
    field :exp, as: :date_time
  end
end
