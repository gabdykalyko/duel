# A phone that receives push notifications for a player, by its Expo push
# token (the app's lib/push.ts registers it after sign-in).
class PushDevice < ApplicationRecord
  TOKEN_FORMAT = /\AExpo(nent)?PushToken\[[^\]]+\]\z/

  belongs_to :user

  enum :platform, { ios: "ios", android: "android" }, validate: true

  validates :token, presence: true, uniqueness: true, format: { with: TOKEN_FORMAT }
  validates :locale, inclusion: { in: User::AVAILABLE_LOCALES }

  def self.digest(secret) = OpenSSL::Digest::SHA256.hexdigest(secret.to_s)

  # A new secret for this phone, of which only the digest is kept. Returns it
  # once, for the app to keep.
  def issue_secret
    SecureRandom.alphanumeric(43).tap { |secret| self.secret_digest = self.class.digest(secret) }
  end

  # Whether another account may take this token over: the phone proves it is
  # the same phone with its secret. A row from before secrets moves as it did.
  def claimable_with?(secret)
    return true if secret_digest.nil?

    secret.present? && ActiveSupport::SecurityUtils.secure_compare(secret_digest, self.class.digest(secret))
  end
end
