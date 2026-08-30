FactoryBot.define do
  factory :user do
    sequence(:phone) { |n| format("+7777%07d", n) }
    sequence(:first_name) { |n| "Player#{n}" }
    last_name { "Almatynskiy" }
    locale { "ru" }
    city { "Almaty" }
  end
end
