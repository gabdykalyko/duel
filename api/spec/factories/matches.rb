FactoryBot.define do
  factory :match do
    challenge { nil }
    sport { nil }
    player1 { nil }
    player2 { nil }
    winner { nil }
    reporter { nil }
    played_at { "2026-04-26 19:20:31" }
    score_data { "" }
    status { 1 }
    reported_at { "2026-04-26 19:20:31" }
    confirmed_at { "2026-04-26 19:20:31" }
  end
end
