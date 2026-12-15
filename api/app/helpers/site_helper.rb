# What the site's pages share: icons, faces, dates and the menu
# (layouts/site.html.erb). The same shapes as the app's components (Glyph,
# Avatar), drawn for the web.
module SiteHelper
  # Interface icons as inline SVG in currentColor: no font, no request, and
  # the colour of whatever they sit in. 24×24, a 1.8 stroke.
  ICONS = {
    trophy: "M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0V4zM17 6h3v1a3 3 0 0 1-3 3M7 6H4v1a3 3 0 0 0 3 3",
    ball: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18zM5.6 5.6c3 2.6 3 10.2 0 12.8M18.4 5.6c-3 2.6-3 10.2 0 12.8",
    calendar: "M4 6h16v14H4zM4 10h16M8 3v4M16 3v4",
    chat: "M4 5h16v11H10l-6 4z",
    bell: "M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 21h4",
    plus: "M12 5v14M5 12h14",
    user: "M12 12a4 4 0 1 0 0-8a4 4 0 0 0 0 8zM4 21a8 8 0 0 1 16 0",
    help: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18zM9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .9-1 1.7M12 17h.01",
    sparkles: "M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.7 1.8 1.8.7-1.8.7L19 21l-.7-1.8-1.8-.7 1.8-.7z",
    logout: "M14 4h5v16h-5M10 8l-4 4 4 4M6 12h10",
    flash: "M13 2L4 14h7l-1 8 9-12h-7z",
    hand: "M8 12V6.5a1.5 1.5 0 0 1 3 0V11M11 10.5V4.5a1.5 1.5 0 0 1 3 0V11M14 11V6a1.5 1.5 0 0 1 3 0v5M17 10a1.5 1.5 0 0 1 3 0v4a7 7 0 0 1-7 7h-1a7 7 0 0 1-5.6-2.8L4.2 15.5a1.5 1.5 0 0 1 2.4-1.8L8 15.5",
    close: "M6 6l12 12M18 6L6 18",
    send: "M21 3L3 10.5l7 2.5 2.5 7zM10 13l11-10",
    check: "M5 12.5l4.5 4.5L19 7",
    chevron: "M9 6l6 6-6 6",
    back: "M15 6l-6 6 6 6",
    balance: "M12 4v16M7 20h10M5 8h14M5 8l-3 6a3 3 0 0 0 6 0zM19 8l-3 6a3 3 0 0 0 6 0z",
    star: "M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.7-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z",
    phone: "M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z",
    share: "M12 3v12M7 8l5-5 5 5M5 14v6h14v-6",
    pin: "M12 21s-6-5.5-6-11a6 6 0 0 1 12 0c0 5.5-6 11-6 11zM12 12.5a2.5 2.5 0 1 0 0-5a2.5 2.5 0 0 0 0 5z",
    info: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18zM12 11v6M12 7.5h.01",
    camera: "M3 8.5A1.5 1.5 0 0 1 4.5 7H8l1.5-2.5h5L16 7h3.5A1.5 1.5 0 0 1 21 8.5v10a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18.5zM12 16.5a3.5 3.5 0 1 0 0-7a3.5 3.5 0 0 0 0 7z",
    edit: "M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4",
    globe: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18zM3 12h18M12 3c2.5 2.5 3.5 5.5 3.5 9s-1 6.5-3.5 9c-2.5-2.5-3.5-5.5-3.5-9s1-6.5 3.5-9z"
  }.freeze

  def icon(name, size: 22, css: nil)
    content_tag(:svg, tag.path(d: ICONS.fetch(name)),
                viewBox: "0 0 24 24", width: size, height: size, fill: "none", stroke: "currentColor",
                "stroke-width": 1.8, "stroke-linecap": "round", "stroke-linejoin": "round",
                "aria-hidden": true, class: [ "shrink-0", css ].compact.join(" "))
  end

  # The same six colours as the app's Avatar, picked from the id, so a player
  # keeps one colour on every screen. Light enough for dark ink in both themes.
  SWATCHES = %w[#9AD1FF #FFB38A #C9B8FF #8EF0C8 #FFD66B #FF9BB5].freeze

  # A face: the photo, or the initials on the player's colour. `who` is a
  # PublicUserSerializer hash (anyone else) or the signed-in User.
  def avatar(who, size: 40, ring: false, css: nil)
    who = who.with_indifferent_access if who.is_a?(Hash)
    id = who[:id].to_i
    photo = who.is_a?(User) ? (rails_blob_path(who.photo, only_path: true) if who.photo.attached?) : who[:photo_url]
    style = "width: #{size}px; height: #{size}px;"
    classes = [ "inline-flex shrink-0 items-center justify-center overflow-hidden rounded-full", ("ring-4 ring-ball" if ring), css ].compact.join(" ")
    if photo.present?
      image_tag(photo, alt: "", class: "#{classes} object-cover", style: style, loading: "lazy")
    else
      first = who[:first_name].to_s.strip.first || who[:full_name].to_s.strip.first || "?"
      last = who[:last_name].to_s.strip.first.to_s
      content_tag(:span, "#{first}#{last}".upcase, class: "#{classes} font-bold", "aria-hidden": true,
                  style: "#{style} background: #{SWATCHES[id.abs % SWATCHES.size]}; color: #0B0E13; font-size: #{(size * 0.36).round}px;")
    end
  end

  # Duel's players are in Kazakhstan, one time zone since 2024: times on the
  # site are its, as on the share cards (MatchCard::TIME_ZONE).
  ZONE = "Asia/Almaty"

  def local_time(time) = time.in_time_zone(ZONE)

  # "19:00".
  def site_clock(time) = local_time(time).strftime("%H:%M")

  # "Сегодня", "Завтра", then "Среда, 17 декабря" — how people say when.
  def site_day(time)
    day = local_time(time).to_date
    today = Time.current.in_time_zone(ZONE).to_date
    return t("app.challenges.today") if day == today
    return t("app.challenges.tomorrow") if day == today + 1

    "#{t("site.date.weekdays")[day.wday]}, #{site_date(day, year: false)}"
  end

  # "Завтра, 19:00".
  def site_when(time) = "#{site_day(time)}, #{site_clock(time)}"

  # "Суббота, 19 декабря, 10:00–14:00": when an arena is on.
  def arena_when(arena) = "#{site_day(arena[:starts_at])}, #{site_clock(arena[:starts_at])}–#{site_clock(arena[:ends_at])}"

  # When the last message in a conversation came: the time today, the date before.
  def chat_time(time)
    local_time(time).to_date == Time.current.in_time_zone(ZONE).to_date ? site_clock(time) : site_date(time, year: false)
  end

  # A datetime-local value: Almaty's wall clock, to the minute.
  def local_input(time) = time && local_time(time).strftime("%Y-%m-%dT%H:%M")

  # Now, down to a quarter hour: the browser counts a 15-minute step from
  # min, so min has to sit on one for 19:30 to be valid.
  def quarter_now
    now = Time.current.in_time_zone(ZONE)
    now.change(min: now.min / 15 * 15)
  end

  # "14 декабря 2026" / "14 желтоқсан 2026": the month names the share cards use.
  def site_date(date, year: true)
    date = date.respond_to?(:in_time_zone) && !date.is_a?(Date) ? local_time(date).to_date : date.to_date
    [ date.day, I18n.t("share.months")[date.month], (date.year if year) ].compact.join(" ")
  end

  # A badge for the menu: nothing at zero, "99+" past 99.
  def count_badge(count, css: "")
    return "".html_safe if count.to_i <= 0

    content_tag(:span, count > 99 ? "99+" : count.to_s,
                class: "inline-flex h-[18px] min-w-[18px] items-center justify-center rounded-pill bg-hot px-1 text-[11px] font-bold leading-none text-hot-ink #{css}")
  end

  # The site's main sections, in the app's order and under the app's names
  # (sections.* in its i18n): Рейтинг · Кто свободен · [+ Вызов] · Игры · Чаты.
  def site_sections
    [
      { key: :rating, label: t("app.sections.rating"), path: SiteNav.path(:rating), icon: :trophy },
      { key: :free, label: t("app.sections.free"), path: SiteNav.path(:free), icon: :ball },
      { key: :games, label: t("app.sections.games"), path: SiteNav.path(:games), icon: :calendar },
      { key: :chats, label: t("app.sections.chats"), path: SiteNav.path(:chats), icon: :chat, badge: unread_counts[:chats] }
    ]
  end

  def current_section?(key) = @section == key

  # The rating as players see it: on the NTRP scale with two decimals
  # ("3.60"), like the app's fmtRating.
  def fmt_rating(score) = score.nil? ? "—" : format("%.2f", score)

  # A change on that scale: "+0.04", "−0.08" (a real minus), "±0.00".
  def fmt_delta(delta)
    abs = format("%.2f", delta.to_f.abs)
    delta.to_f.positive? ? "+#{abs}" : (delta.to_f.negative? ? "−#{abs}" : "±#{abs}")
  end

  # A PublicUserSerializer hash's name, or a dash for somebody who has none.
  def player_name(user) = user.with_indifferent_access[:full_name].presence || "—"

  # "NTRP 3.0–4.0", "от уровня «NTRP 3.0»": a posting's level range.
  def level_range(min, max)
    if min && max then t("app.levels.ntrp", level: min == max ? min : "#{min}–#{max}")
    elsif min then t("app.games.level_from_only", level: t("app.levels.ntrp", level: min))
    elsif max then t("app.games.level_to_only", level: t("app.levels.ntrp", level: max))
    end
  end

  # A filter chip, as the app's: dark when on.
  def chip_classes(on)
    [ "inline-flex min-h-9 shrink-0 items-center rounded-pill border px-3.5 text-[13px] font-semibold no-underline whitespace-nowrap",
      on ? "border-text bg-text text-bg" : "border-line text-muted hover:border-muted hover:text-text" ].join(" ")
  end

  # A button-shaped link or submit, in the three kinds the app uses.
  BUTTONS = {
    primary: "bg-hot text-hot-ink hover:brightness-95",
    secondary: "border border-line bg-surface text-text hover:bg-surface2",
    ghost: "text-muted hover:text-text hover:bg-surface2"
  }.freeze

  def button_classes(kind = :primary, css: nil)
    [ "inline-flex min-h-11 items-center justify-center gap-2 rounded-md px-4 text-[15px] font-semibold no-underline transition disabled:opacity-50 cursor-pointer",
      BUTTONS.fetch(kind), css ].compact.join(" ")
  end
end
