FactoryBot.define do
  factory :court do
    sequence(:name) { |n| "Корт #{n}" }
    city { "Алматы" }
    district { "Бостандыкский" }
    active { true }
  end
end
