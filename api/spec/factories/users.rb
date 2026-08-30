FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "player#{n}@duel.test" }
    password { "password123" }
    sequence(:first_name) { |n| "Player#{n}" }
    last_name { "Almatynskiy" }
    locale { "ru" }
    city { "Almaty" }
  end
end
