# A new account starts with the photo its owner has in Telegram, the way it
# starts with their Telegram name: a default they can change or remove on the
# profile. Asked once, right after the first sign-in; a person who hides their
# photo from strangers, or has none, simply starts without one.
class TelegramPhotoJob < ApplicationJob
  queue_as :default

  # Telegram keeps several sizes of each photo; the largest up to this side is
  # plenty for an avatar.
  MAX_SIDE = 640

  discard_on ActiveJob::DeserializationError

  def perform(user_id)
    user = User.active.find_by(id: user_id)
    return if user.nil? || user.telegram_id.nil? || user.photo.attached? || !TelegramBot.configured?

    sizes = TelegramBot.call("getUserProfilePhotos", user_id: user.telegram_id, limit: 1)
                       .dig("result", "photos", 0)
    return if sizes.blank?

    size = sizes.select { |s| [ s["width"].to_i, s["height"].to_i ].max <= MAX_SIDE }.last || sizes.first
    bytes = TelegramBot.download(size["file_id"], max_bytes: User::PHOTO_MAX_BYTES)
    return if bytes.nil?

    # The same check an upload gets (MeController#photo_upload_error): what the
    # bytes are, not what anybody says they are.
    type = Marcel::MimeType.for(StringIO.new(bytes))
    return unless User::PHOTO_CONTENT_TYPES.include?(type)

    user.photo.attach(io: StringIO.new(bytes), filename: "telegram.#{type.split('/').last}", content_type: type)
  rescue TelegramBot::Failed => e
    # A photo is a nicety; the account works without it.
    Rails.logger.warn("[telegram] photo for user #{user_id} not taken: #{e.message}")
  end
end
