class Avo::Resources::Challenge < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :challenger, as: :belongs_to
    field :opponent, as: :belongs_to
    field :sport, as: :belongs_to
    field :proposed_at, as: :date_time
    field :scheduled_for, as: :date_time
    field :status, as: :number
    field :message, as: :textarea
  end
end
