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

  # Nil while provisional — see Rating#public_score.
  attribute :score do |rating|
    rating.public_score
  end

  attribute :provisional do |rating|
    rating.provisional?
  end

  attribute :matches_to_calibrate do |rating|
    rating.matches_to_calibrate
  end

  attribute :confidence do |rating|
    rating.confidence
  end

  attribute :reliability do |rating|
    rating.reliability
  end
end
