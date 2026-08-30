FactoryBot.define do
  factory :match do
    sport
    player1 { association :user, strategy: :create }
    player2 { association :user, strategy: :create }
    winner   { player1 }
    reporter { player1 }
    played_at   { 1.hour.ago }
    reported_at { Time.current }
    score_data  { { "sets" => [ [ 6, 4 ], [ 6, 3 ] ] } }
    status { :reported }

    trait :confirmed do
      status { :confirmed }
      confirmed_at { Time.current }
    end
  end
end
