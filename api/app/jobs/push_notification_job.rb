# The phone side of an in-app notification (Notification, the bell): the same
# event, pushed to the player's phones. Separate from the row, so a failed push
# never loses the notification, and retried on its own.
class PushNotificationJob < ApplicationJob
  queue_as :default

  retry_on StandardError, wait: :polynomially_longer, attempts: 5

  def perform(notification_id)
    notification = Notification.includes(:user).find_by(id: notification_id)
    return if notification.nil? || notification.user.gone? || notification.read_at

    PushSender.new.deliver([ notification.user ]) { message_for(notification) }
  end

  private

  # What happened, in a few generic words, and where the tap leads — never who
  # or what they wrote.
  def message_for(notification)
    PushSender::Message.new(
      title: I18n.t("push.title"),
      body: I18n.t("push.kinds.#{notification.kind}", default: I18n.t("push.generic")),
      data: { kind: notification.kind, id: notification.id, url: NotificationSerializer.new(notification).serializable_hash["href"] }.compact
    )
  end
end
