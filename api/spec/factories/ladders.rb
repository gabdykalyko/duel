FactoryBot.define do
  factory :ladder do
    sport { Sport.find_by!(slug: "tennis") }
    sequence(:name) { |n| "Лестница #{n}" }
    city { "Алматы" }
    reach { 3 }
  end
end
