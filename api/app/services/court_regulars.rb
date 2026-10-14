# «Завсегдатай корта»: on each listed court, whoever played the most confirmed
# matches there in the last 90 days (Strava's Local Legends). It rewards turning
# up, not winning — a 2.5 who plays every Saturday holds it over a 5.0 who came
# once — and nobody holds it on fewer than three matches.
#
# Counted on read, not stored: one grouped query, and a title that lapses by
# itself when somebody stops coming. A tie goes to whoever played there last.
# Only players who are on the leaderboard can hold it — a title on a court is
# public, and hiding from the leaderboard says not to make one public.
class CourtRegulars
  WINDOW = 90.days
  MIN_MATCHES = 3

  Regular = Struct.new(:court, :user_id, :matches, keyword_init: true)

  # { court_id => Regular } for the given courts (all of them when nil).
  def self.holders(court_ids: nil)
    rows = counts(court_ids:)
    best = rows.group_by { |r| r["court_id"] }.transform_values do |list|
      list.max_by { |r| [ r["matches"].to_i, r["last_played"].to_s ] }
    end
    courts = Court.where(id: best.keys).index_by(&:id)
    best.to_h do |court_id, r|
      [ court_id, Regular.new(court: courts[court_id], user_id: r["user_id"].to_i, matches: r["matches"].to_i) ]
    end
  end

  # The courts this player is the regular of, most matches first.
  def self.of(user)
    court_ids = Challenge.involving(user).where.not(court_id: nil).joins(:match)
                         .merge(recent_matches).distinct.pluck(:court_id)
    return [] if court_ids.empty?

    holders(court_ids:).values.select { |r| r.user_id == user.id }.sort_by { |r| -r.matches }
  end

  # How a profile carries it: [{ court_id, label, matches }].
  def self.as_json(user)
    of(user).map { |r| { court_id: r.court.id, label: r.court.label, matches: r.matches } }
  end

  # Told once per court, after a match there is confirmed, the first time it
  # makes them the regular. Losing it again is not announced: the point is to
  # thank somebody for coming, not to tell them off for stopping.
  def self.after(match)
    court = match.challenge&.court
    return unless court && match.status_confirmed?

    holder = holders(court_ids: [ court.id ])[court.id]
    player = [ match.player1, match.player2 ].find { |p| p.id == holder&.user_id }
    return unless player

    told = player.notifications.kind_milestone
                 .where("data->>'milestone' = 'court_regular' AND (data->>'court_id')::bigint = ?", court.id)
    return if told.exists?

    Notification.create_safely(player, :milestone, {
      milestone: "court_regular", court_id: court.id, court_label: court.label,
      matches: holder.matches, match_id: match.id
    })
  end

  def self.recent_matches
    Match.status_confirmed.where(played_at: WINDOW.ago..)
  end

  def self.counts(court_ids:)
    scope = recent_matches.joins(:challenge).where.not(challenges: { court_id: nil })
    scope = scope.where(challenges: { court_id: court_ids }) if court_ids
    sql = <<~SQL
      SELECT played.court_id, p.user_id, COUNT(*) AS matches, MAX(played.played_at) AS last_played
      FROM (#{scope.select('challenges.court_id, matches.played_at, matches.player1_id, matches.player2_id').to_sql}) played
      CROSS JOIN LATERAL (VALUES (played.player1_id), (played.player2_id)) AS p(user_id)
      JOIN users ON users.id = p.user_id
      WHERE users.show_in_leaderboard AND users.suspended_at IS NULL AND users.deleted_at IS NULL
      GROUP BY played.court_id, p.user_id
      HAVING COUNT(*) >= #{MIN_MATCHES.to_i}
    SQL
    Match.connection.select_all(sql).to_a
  end
  private_class_method :counts
end
