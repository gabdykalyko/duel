class Avo::Resources::Rating < Avo::BaseResource
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    field :user, as: :belongs_to
    field :sport, as: :belongs_to
    field :self_declared_level, as: :select, options: Ntrp::LEVELS.index_by(&:itself), include_blank: "—", help: "NTRP, названный игроком до результатов"
    field :mu, as: :number
    field :rd, as: :number
    field :volatility, as: :number
    field :matches_played, as: :number
  end
end
