class Notification < ApplicationRecord
  belongs_to :user

  enum :kind, {
    challenge_received:     0,
    challenge_accepted:     1,
    challenge_declined:     2,
    challenge_cancelled:    3,
    match_reported:         4,
    match_confirmed:        5,
    match_disputed:         6,
    conversation_requested: 7,
    conversation_accepted:  8,
    match_corrected:        9,
    match_voided:          10,
    report_filed:          11,
    open_game_responded:   12,
    open_game_closed:      13,
    game_reminder:         14,
    game_attending:        15,
    no_show_reported:      16,
    game_scheduled:        17,
    league_started:        18,
    league_finished:       19,
    milestone:             20,
    announcement:          21,
    open_game_reopened:    22,
    ladder_moved:          23,
    arena_paired:          24,
    arena_finished:        25,
    open_game_nearby:      26
  }, prefix: true

  # The same event on the player's phones, when they have registered one.
  after_create_commit :push_to_phones

  scope :unread, -> { where(read_at: nil) }
  scope :recent, -> { order(created_at: :desc) }

  # Convenience for controllers — never raises (notification failure
  # shouldn't break the action that triggered it).
  def self.create_safely(user, kind, data = {})
    user.notifications.create!(kind: kind, data: data)
  rescue StandardError => e
    Rails.logger.warn("Notification creation failed: #{e.class}: #{e.message}")
    nil
  end

  private

  def push_to_phones
    PushNotificationJob.perform_later(id) if user.push_devices.exists?
  end
end
