class CourtSerializer
  include Alba::Resource

  attributes :id, :name, :city, :district, :address, :phone, :url

  attribute :label do |court|
    court.label
  end
end
