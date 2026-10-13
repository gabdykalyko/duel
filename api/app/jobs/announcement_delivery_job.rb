# One notification per recipient, in their language, inserted in batches.
class AnnouncementDeliveryJob < ApplicationJob
  queue_as :default

  def perform(announcement_id)
    announcement = Announcement.find_by(id: announcement_id)
    return unless announcement&.sent_at
    return if announcement.recipients_count # delivered already

    now = Time.current
    count = 0
    announcement.recipients.select(:id, :locale).find_in_batches(batch_size: 500) do |users|
      rows = users.map do |u|
        {
          user_id: u.id,
          kind: Notification.kinds[:announcement],
          data: { announcement_id: announcement.id, text: announcement.body_for(u.locale), link: announcement.link.presence },
          created_at: now, updated_at: now
        }
      end
      Notification.insert_all(rows)
      count += rows.size
    end
    announcement.update!(recipients_count: count)
  end
end
