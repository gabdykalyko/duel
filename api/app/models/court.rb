class Court < ApplicationRecord
  validates :name, :city, presence: true
  validates :name, uniqueness: { scope: :city }

  scope :active, -> { where(active: true) }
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
