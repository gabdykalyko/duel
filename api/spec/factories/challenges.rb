FactoryBot.define do
  factory :challenge do
    challenger { association :user, strategy: :create }
    opponent   { association :user, strategy: :create }
    sport
    proposed_at { Time.current }
    status { :pending }
  end
end
