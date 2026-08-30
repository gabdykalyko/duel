FactoryBot.define do
  factory :message do
    conversation
    sender { conversation.requester }
    body { "Привет! Сыграем в субботу?" }
  end
end
