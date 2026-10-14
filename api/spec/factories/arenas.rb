FactoryBot.define do
  factory :arena do
    sport { Sport.find_by!(slug: "tennis") }
    host { association :user, strategy: :create }
    sequence(:name) { |n| "Арена #{n}" }
    city { "Алматы" }
    location { "Almaty Arena" }
    starts_at { 1.hour.ago }
    ends_at { 3.hours.from_now }
    courts_count { 2 }
  end
end
