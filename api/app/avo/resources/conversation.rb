class Avo::Resources::Conversation < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :user1, as: :belongs_to
    field :user2, as: :belongs_to
    field :last_message_at, as: :date_time
  end
end
