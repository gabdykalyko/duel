FactoryBot.define do
  factory :rating do
    user { nil }
    sport { nil }
    self_declared_level { 1 }
    mu { 1.5 }
    rd { 1.5 }
    volatility { 1.5 }
    matches_played { 1 }
  end
end
