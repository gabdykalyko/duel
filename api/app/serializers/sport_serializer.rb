class SportSerializer
  include Alba::Resource

  attributes :id, :slug, :active, :name_translations

  attribute :name do |sport|
    sport.name(I18n.locale)
  end
end
