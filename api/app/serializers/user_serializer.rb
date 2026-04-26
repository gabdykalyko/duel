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
end
