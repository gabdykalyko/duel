FactoryBot.define do
  factory :message do
    conversation { nil }
    sender { nil }
    body { "MyText" }
    read_at { "2026-04-26 20:40:21" }
  end
end
