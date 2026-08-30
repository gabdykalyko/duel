FactoryBot.define do
  factory :jwt_denylist do
    sequence(:jti) { |n| "jti-#{n}" }
    exp { 30.days.from_now }
  end
end
