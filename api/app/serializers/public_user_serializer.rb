class PublicUserSerializer
  include Alba::Resource

  attributes :id, :first_name, :bio

  attribute :last_name do |user|
    user.show_full_name ? user.last_name : nil
  end

  attribute :full_name do |user|
    user.show_full_name ? user.full_name : user.short_name
  end

  attribute :city do |user|
    user.show_city ? user.city : nil
  end

  attribute :district do |user|
    user.show_district ? user.district : nil
  end

  attribute :photo_url do |user|
    next nil unless user.photo.attached?
    host = ENV.fetch("APP_HOST", "localhost:3030")
    Rails.application.routes.url_helpers.rails_blob_url(user.photo, host: host)
  end
end
