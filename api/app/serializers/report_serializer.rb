class ReportSerializer
  include Alba::Resource

  attributes :id, :reason, :status, :details, :created_at

  attribute :reported do |report|
    PublicUserSerializer.new(report.reported).serializable_hash
  end
end
