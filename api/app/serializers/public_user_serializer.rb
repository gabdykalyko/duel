class PublicUserSerializer
  include Alba::Resource

  attributes :id, :first_name, :bio

  attribute :last_name do |user|
    user.show_full_name ? user.last_name : nil
  end

  # A deleted account still sits on the other side of old matches and chats;
  # it is shown as what it is, not as a blank.
  attribute :full_name do |user|
    if user.deleted?
      I18n.t("users.deleted_name")
    else
      user.show_full_name ? user.full_name : user.short_name
    end
  end

  attribute :deleted do |user|
    user.deleted?
  end

  attribute :city do |user|
    user.show_city ? user.city : nil
  end

  attribute :district do |user|
    user.show_district ? user.district : nil
  end

  # Off unless a caller asks for it by name. This serializer also answers the
  # public invite card and every leaderboard row, so a phone that leaked in by
  # default would leak everywhere; the caller decides, and
  # User#shares_phone_with? is the only thing that may say yes.
  trait :with_phone do
    attributes :phone
  end

  # Hands the decision to the model, and keeps the trait out of call sites.
  def self.for_viewer(user, viewer)
    new(user, with_traits: user.shares_phone_with?(viewer) ? :with_phone : nil)
  end

  attribute :photo_url do |user|
    next nil unless user.photo.attached?
    host = ENV.fetch("APP_HOST", "localhost:3030")
    Rails.application.routes.url_helpers.rails_blob_url(user.photo, host: host)
  end
end
