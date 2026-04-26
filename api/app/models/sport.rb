class Sport < ApplicationRecord
  has_many :ratings, dependent: :restrict_with_error

  validates :slug, presence: true, uniqueness: true
  validates :name_translations, presence: true

  scope :active, -> { where(active: true) }

  def name(locale = I18n.locale)
    name_translations[locale.to_s] || name_translations["en"] || slug.titleize
  end
end
