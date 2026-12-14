FactoryBot.define do
  factory :user do
    # The account is a Telegram id; the phone is an optional profile field.
    sequence(:telegram_id) { |n| 600_000_000 + n }
    sequence(:first_name) { |n| "Player#{n}" }
    last_name { "Almatynskiy" }
    locale { "ru" }
    city { "Almaty" }
  end
end
