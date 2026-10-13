# See CreateAnnouncements. Sent from Avo (Avo::Actions::SendAnnouncement); the
# notifications themselves go out from AnnouncementDeliveryJob.
class Announcement < ApplicationRecord
  # News, not a feed: a player hears from the operator at most once a week.
  MIN_INTERVAL = 7.days
  BODY_LIMIT = 280

  validates :body_ru, presence: true
  validates :body_ru, :body_kk, :body_en, length: { maximum: BODY_LIMIT }
  validates :city, inclusion: { in: Cities::ALL }, allow_blank: true
  # Somewhere inside the app — never an outside address in a notification.
  validates :link, format: { with: %r{\A/[a-z0-9/_-]*\z} }, allow_blank: true

  class TooSoon < StandardError; end
  class AlreadySent < StandardError; end

  def body_for(locale)
    public_send("body_#{locale}").presence || body_ru
  rescue NoMethodError
    body_ru
  end

  def recipients
    users = User.active.where.not(onboarded_at: nil)
    city.present? ? users.where(city: city) : users
  end

  # Marks it sent and hands the delivery to a job. Refuses a second send, and a
  # send inside a week of the last one.
  def send!
    transaction do
      lock!
      raise AlreadySent if sent_at.present?

      last = self.class.where.not(sent_at: nil).where.not(id: id).maximum(:sent_at)
      raise TooSoon if last && last > MIN_INTERVAL.ago

      update!(sent_at: Time.current)
    end
    AnnouncementDeliveryJob.perform_later(id)
  end
end
