class RatingSerializer
  include Alba::Resource

  attributes :id, :matches_played

  attribute :sport_slug do |rating|
    rating.sport.slug
  end

  attribute :sport_name do |rating|
    rating.sport.name(I18n.locale)
  end

  attribute :level do |rating|
    rating.self_declared_level
  end

  attribute :score do |rating|
    rating.display_score
  end
end
