class Court < ApplicationRecord
  validates :name, :city, presence: true
  validates :name, uniqueness: { scope: :city }

  validates :latitude, numericality: { in: -90..90 }, allow_nil: true
  validates :longitude, numericality: { in: -180..180 }, allow_nil: true

  scope :active, -> { where(active: true) }

  EARTH_KM = 6371.0

  # "43.2389, 76.8897" as 2GIS copies it — how the operator fills both at once.
  def coordinates = latitude && longitude ? "#{latitude}, #{longitude}" : nil

  def coordinates=(text)
    lat, lng = text.to_s.split(/[,;\s]+/).reject(&:blank?).map { |n| Float(n, exception: false) }
    self.latitude, self.longitude = lat && lng ? [ lat, lng ] : [ nil, nil ]
  end

  def located? = latitude.present? && longitude.present?

  # Kilometres from a point, along the ground (haversine); nil if the court has
  # no coordinates.
  def distance_km(lat, lng)
    return nil unless located?

    to_rad = Math::PI / 180
    dlat = (latitude.to_f - lat) * to_rad
    dlng = (longitude.to_f - lng) * to_rad
    a = Math.sin(dlat / 2)**2 + Math.cos(lat * to_rad) * Math.cos(latitude.to_f * to_rad) * Math.sin(dlng / 2)**2
    2 * EARTH_KM * Math.asin(Math.sqrt(a))
  end
  scope :in_city, ->(city) { city.present? ? where(city: city) : all }

  # What the challenge form stores in Challenge#location.
  def label
    [ name, district ].compact_blank.join(" · ")
  end

  # The listed court a typed place means: its label as the form offers it, its
  # bare name, or its name followed by more ("Almaty Arena, корт 3"). A court
  # in `city` wins over a namesake elsewhere. Nil when it is none of them —
  # the text still stands on its own.
  def self.matching(text, city: nil)
    place = text.to_s.strip.downcase
    return nil if place.blank?

    candidates = active.select do |court|
      name = court.name.downcase
      place == court.label.downcase || place == name ||
        (place.start_with?(name) && place[name.length].match?(/[^[:alnum:]]/))
    end
    # The longest name is the most specific: "Arena" must not take "Arena Park".
    candidates.max_by { |court| [ court.city == city ? 1 : 0, court.name.length ] }
  end
end
