class UserSerializer
  include Alba::Resource

  attributes :id,
             :email,
             :first_name,
             :last_name,
             :locale,
             :city,
             :district,
             :gender,
             :dob,
             :bio,
             :phone,
             :phone_verified_at,
             :telegram_username,
             :admin,
             :created_at,
             :onboarded_at,
             :invite_token,
             :show_in_leaderboard,
             :show_full_name,
             :show_phone_to_opponents,
             :show_city,
             :show_district

  attribute :full_name do |user|
    user.full_name
  end

  attribute :turnout do |user|
    user.turnout
  end

  # False when the terms changed since this player last accepted them; the
  # clients then ask again (PATCH /me/terms).
  attribute :terms_current do |user|
    Legal.current?(user)
  end

  attribute :regular_at do |user|
    CourtRegulars.as_json(user)
  end

  attribute :photo_url do |user|
    next nil unless user.photo.attached?
    host = ENV.fetch("APP_HOST", "localhost:3030")
    Rails.application.routes.url_helpers.rails_blob_url(user.photo, host: host)
  end

  attribute :ratings do |user|
    user.ratings.includes(:sport).map do |rating|
      RatingSerializer.new(rating).serializable_hash
    end
  end
end
