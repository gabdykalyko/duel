FactoryBot.define do
  factory :challenge do
    challenger { nil }
    opponent { nil }
    sport { nil }
    proposed_at { "2026-04-26 19:20:30" }
    scheduled_for { "2026-04-26 19:20:30" }
    status { 1 }
    message { "MyText" }
  end
end
