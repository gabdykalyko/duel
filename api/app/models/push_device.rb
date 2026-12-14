# A phone that receives push notifications for a player, by its Expo push
# token (the app's lib/push.ts registers it after sign-in).
class PushDevice < ApplicationRecord
  TOKEN_FORMAT = /\AExpo(nent)?PushToken\[[^\]]+\]\z/

  belongs_to :user

  enum :platform, { ios: "ios", android: "android" }, validate: true

  validates :token, presence: true, uniqueness: true, format: { with: TOKEN_FORMAT }
  validates :locale, inclusion: { in: User::AVAILABLE_LOCALES }
end
