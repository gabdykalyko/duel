class NotificationSerializer
  include Alba::Resource

  attributes :id, :kind, :data, :read_at, :created_at

  attribute :href do |n|
    case n.kind
    when "conversation_requested", "conversation_accepted"
      cid = n.data["conversation_id"]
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
      "/arenas/#{n.data['arena_id']}"
    when "announcement"
      n.data["link"].presence
    when "open_game_closed", "open_game_reopened", "open_game_nearby"
      "/games"
    when "report_filed"
      # Only an operator ever gets this one; their own profile view is the
      # fastest way to the person and to the rest of what they have done.
      n.data["reported_id"] ? "/players/#{n.data["reported_id"]}" : nil
    end
  end
end
