class Avo::Resources::Message < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :conversation, as: :belongs_to
    field :sender, as: :belongs_to
    field :body, as: :textarea
    field :read_at, as: :date_time
  end
end
