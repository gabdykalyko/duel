FactoryBot.define do
  factory :report do
    reporter { association :user, strategy: :create }
    reported { association :user, strategy: :create }
    reason { :no_show }
    details { "Не пришёл на корт и не ответил в чате" }
  end
end
