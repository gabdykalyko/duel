# What a notification says: the app's words (mobile/app/notifications.tsx,
# t("app.notifications.…")), filled from the data the event stored.
module NotificationsHelper
  def notification_text(notification)
    data = notification.data.to_h.with_indifferent_access
    return data[:text].to_s if notification.kind_announcement?

    t("app.#{notification_key(notification.kind, data)}",
      actor: data[:actor_full_name].presence || "—",
      sport: data[:sport_name].to_s,
      reported: data[:reported_name].presence || "—",
      when: notification_time(data[:scheduled_for]),
      where: data[:location].present? ? ", #{data[:location]}" : "",
      season: data[:season_name].to_s,
      division: data[:division_name].to_s,
      opponents: data[:opponents] || 0,
      place: data[:place] || "?",
      players: data[:players] || "?",
      score: data[:score].nil? ? "" : fmt_rating(data[:score].to_f),
      gap: data[:gap].nil? ? "" : fmt_rating(data[:gap].to_f),
      days: data[:days].to_s,
      court_label: data[:court_label].to_s,
      matches: data[:matches].to_s,
      ladder: data[:ladder_name].to_s,
      position: data[:position].to_s,
      arena: data[:arena_name].to_s,
      court: data[:court].to_s,
      points: data[:points].to_s,
      default: t("app.notifications.title"))
  end

  private

  def notification_key(kind, data)
    case kind
    when "match_reported" then data[:you_won] ? "notifications.match_reported_won" : "notifications.match_reported_lost"
    when "match_confirmed" then data[:you_won] ? "notifications.match_confirmed_won" : "notifications.match_confirmed_lost"
    when "game_reminder" then "notifications.game_reminder_#{data[:reminder] == 'soon' ? 'soon' : 'day'}"
    when "milestone" then "notifications.milestone_#{data[:milestone]}"
    when "ladder_moved" then "notifications.ladder_#{data[:result]}"
    else "notifications.#{kind}"
    end
  end

  # The game's own time, in Almaty, as a date: "Суббота, 18 октября, 19:00"
  # ("сб, 18 окт., 19:00" in the app). Not "Завтра": the notice stays on the
  # list for days after.
  def notification_time(iso)
    time = iso.present? && Time.zone.parse(iso.to_s)
    return "" unless time

    "#{t('site.date.weekdays')[local_time(time).wday]}, #{site_date(time, year: false)}, #{site_clock(time)}"
  rescue ArgumentError
    ""
  end
end
