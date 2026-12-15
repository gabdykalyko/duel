module Site
  # The bell (the app's notifications screen): the 50 most recent, the unread
  # ones marked, each one opening where it leads (Notification#href, the same
  # the API gives the app) and marked read on the way.
  class NotificationsController < SiteController
    before_action { @section = :notifications }

    def index
      @notifications = current_player.notifications.recent.limit(50).to_a
    end

    # POST /notifications/:id/open
    def open
      notification = current_player.notifications.find(params[:id])
      notification.read!
      href = notification.href
      return redirect_to site_notifications_path, status: :see_other if href.blank?

      # An announcement may link out (an operator writes it in Avo); every
      # other kind is a path of this site.
      if href.start_with?("https://", "http://")
        redirect_to href, allow_other_host: true, status: :see_other
      else
        redirect_to safe_next(href, site_notifications_path), status: :see_other
      end
    end

    # POST /notifications/read_all
    def read_all
      current_player.notifications.unread.update_all(read_at: Time.current)
      redirect_to site_notifications_path, status: :see_other
    end
  end
end
