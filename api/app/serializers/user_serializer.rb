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
             :admin,
             :created_at

  attribute :full_name do |user|
    user.full_name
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
