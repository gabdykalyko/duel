FactoryBot.define do
  factory :league_season, class: "League::Season" do
    sport { Sport.find_by!(slug: "tennis") }
    sequence(:name) { |n| "Сезон #{n}" }
    city { "Алматы" }
    starts_at { 1.day.from_now }
    ends_at { 6.weeks.from_now }
    division_size { 4 }
  end
end
