FactoryBot.define do
  factory :jwt_denylist do
    jti { "MyString" }
    exp { "2026-04-26 18:25:17" }
  end
end
