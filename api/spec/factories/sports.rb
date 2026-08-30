FactoryBot.define do
  factory :sport do
    sequence(:slug) { |n| "sport-#{n}" }
    name_translations { { "ru" => "Теннис", "kk" => "Теннис", "en" => "Tennis" } }
    active { true }

    # The seeded sport every other factory leans on.
    factory :tennis do
      slug { "tennis" }
      initialize_with { Sport.find_or_initialize_by(slug: "tennis") }
    end
  end
end
