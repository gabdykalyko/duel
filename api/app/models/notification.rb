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

  # Where reading it leads: a path the site and the app both have (the
  # app drops the site's prefix, +native-intent.tsx), or an announcement's
  # own link; nil when it leads nowhere.
  def href
    case kind
    when "conversation_requested", "conversation_accepted"
      cid = data["conversation_id"]
      cid ? "/chat/#{cid}" : "/chat"
    when "match_reported", "match_confirmed", "match_disputed"
      "/challenges"
    when "challenge_received", "challenge_accepted", "challenge_declined", "challenge_cancelled"
      "/challenges"
    when "open_game_responded", "game_reminder", "game_attending", "no_show_reported", "match_corrected", "match_voided",
         "game_scheduled"
      "/challenges"
    when "league_started", "league_finished"
      "/league"
    when "milestone"
      "/me"
    when "ladder_moved"
      "/league"
    when "arena_paired", "arena_finished"
      "/arenas/#{data['arena_id']}"
    when "announcement"
      data["link"].presence
    when "open_game_closed", "open_game_reopened", "open_game_nearby"
      "/games"
    when "report_filed"
      # Only an operator ever gets this one; their own profile view is the
      # fastest way to the person and to the rest of what they have done.
      data["reported_id"] ? "/players/#{data["reported_id"]}" : nil
    end
  end

  def unread? = read_at.nil?

  def read! = read_at || update!(read_at: Time.current)

  private

  def push_to_phones
    PushNotificationJob.perform_later(id) if user.push_devices.exists?
  end
end
