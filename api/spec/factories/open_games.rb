FactoryBot.define do
  factory :open_game do
    user
    sport { Sport.find_by!(slug: "tennis") }
    starts_at { 2.days.from_now.change(min: 0) }
    city { "Алматы" }
    location { "Almaty Arena" }
    status { :open }
  end
end
