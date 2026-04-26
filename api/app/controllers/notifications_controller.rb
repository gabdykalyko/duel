class NotificationsController < ApplicationController
  before_action :authenticate_user!

  def index
    notifs = current_user.notifications.recent
    notifs = notifs.unread if params[:unread] == "true"
    notifs = notifs.limit(50)
    render json: {
      notifications: notifs.map { |n| NotificationSerializer.new(n).serializable_hash },
      unread_count: current_user.notifications.unread.count,
    }
  end

  def read
    notif = current_user.notifications.find(params[:id])
    notif.update!(read_at: Time.current) if notif.read_at.nil?
    render json: { notification: NotificationSerializer.new(notif).serializable_hash }
  end

  def read_all
    current_user.notifications.unread.update_all(read_at: Time.current)
    head :no_content
  end
end
