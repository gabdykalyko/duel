class PublicUserSerializer
  include Alba::Resource

  attributes :id, :first_name, :last_name, :city, :district

  attribute :full_name do |user|
    user.full_name
  end

  attribute :photo_url do |user|
    next nil unless user.photo.attached?
    host = ENV.fetch("APP_HOST", "localhost:3030")
    Rails.application.routes.url_helpers.rails_blob_url(user.photo, host: host)
  end
end
