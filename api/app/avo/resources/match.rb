class Avo::Resources::Match < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :challenge, as: :belongs_to
    field :sport, as: :belongs_to
    field :player1, as: :belongs_to
    field :player2, as: :belongs_to
    field :winner, as: :belongs_to
    field :reporter, as: :belongs_to
    field :played_at, as: :date_time
    field :score_data, as: :code
    field :status, as: :number
    field :reported_at, as: :date_time
    field :confirmed_at, as: :date_time
  end
end
