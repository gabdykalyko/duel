FactoryBot.define do
  factory :block do
    blocker { association :user, strategy: :create }
    blocked { association :user, strategy: :create }
  end
end
