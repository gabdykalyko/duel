class Court < ApplicationRecord
  validates :name, :city, presence: true
  validates :name, uniqueness: { scope: :city }

  scope :active, -> { where(active: true) }
  scope :in_city, ->(city) { city.present? ? where(city: city) : all }

  # What the challenge form stores in Challenge#location.
  def label
    [ name, district ].compact_blank.join(" · ")
  end
end
