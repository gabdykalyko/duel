class CourtSerializer
  include Alba::Resource

  attributes :id, :name, :city, :district, :address, :phone, :url

  attribute :latitude do |court|
    court.latitude&.to_f
  end

  attribute :longitude do |court|
    court.longitude&.to_f
  end

  attribute :label do |court|
    court.label
  end
end
