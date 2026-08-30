FactoryBot.define do
  factory :notification do
    user
    kind { :challenge_received }
    data { { "challenge_id" => 1 } }
  end
end
