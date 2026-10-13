# The picture WhatsApp and Telegram show when a match link is pasted: 1200×630,
# the size both unfurl as a large preview. Drawn as SVG and rasterised by libvips,
# which the API already has for photos; the text needs a font with Cyrillic and
# Kazakh letters (DejaVu, `fonts-dejavu-core` in the Dockerfile).
#
# Only what any signed-in player could already see goes on it: the two names as
# their privacy settings allow, the score, the court, and the sharer's own rating
# change — never the opponent's.
class MatchCard
  WIDTH = 1200
  HEIGHT = 630
  NAME_LIMIT = 26
  TIME_ZONE = "Asia/Almaty"

  def initialize(share)
    @share = share
    @match = share.match
    @locale = User::AVAILABLE_LOCALES.include?(share.user.locale) ? share.user.locale : "ru"
  end

  # Active Storage blocks libvips' untrusted loaders process-wide, SVG among
  # them, because uploads go through it. This unblocks only the in-memory SVG
  # loader, which nothing but this class feeds, and only with markup it wrote
  # itself; the file and stream loaders that an upload would reach stay blocked.
  #
  # Required here, not at the top: a machine without libvips can still boot and
  # eager-load the app, and only drawing the picture needs it.
  def png
    require "vips"
    Vips.block("VipsForeignLoadSvgBuffer", false)
    Vips::Image.svgload_buffer(svg).write_to_buffer(".png")
  end

  def svg
    I18n.with_locale(@locale) { draw }
  end

  def title
    I18n.with_locale(@locale) do
      I18n.t("share.title", winner: name_of(winner), loser: name_of(loser), score: score(", "))
    end
  end

  def description
    I18n.with_locale(@locale) do
      I18n.t("share.description", when: day, where: @match.challenge&.location.present? ? ", #{@match.challenge.location}" : "")
    end
  end

  # What goes in the message next to the link.
  def message
    I18n.with_locale(@locale) do
      I18n.t("share.message", winner: name_of(winner), loser: name_of(loser), score: score(", "))
    end
  end

  def locale = @locale

  private

  def winner = @match.winner_id == @match.player1_id ? @match.player1 : @match.player2
  def loser  = @match.winner_id == @match.player1_id ? @match.player2 : @match.player1

  # What PublicUserSerializer would show a signed-in stranger.
  def name_of(user)
    PublicUserSerializer.new(user).serializable_hash["full_name"] || "—"
  end

  # From the winner's side: "6:3  6:4" on the card, "6:3, 6:4" in a sentence.
  def score(separator = "  ")
    sets = Array(@match.sets)
    sets = sets.map(&:reverse) unless @match.winner_id == @match.player1_id
    sets.map { |a, b| "#{a}:#{b}" }.join(separator)
  end

  def day
    at = @match.played_at.in_time_zone(TIME_ZONE)
    "#{at.day} #{I18n.t('share.months')[at.month]}"
  end

  def delta = @match.rating_delta(@share.slot)

  def rating_line
    return nil if delta.nil?

    to = @match.rating_changes.dig(@share.slot.to_s, "mu_after").round
    sign = delta.negative? ? "−#{delta.abs}" : "+#{delta}"
    I18n.t("share.rating", name: name_of(@share.user), to: to, delta: sign)
  end

  def fit(text) = text.length > NAME_LIMIT ? "#{text[0, NAME_LIMIT - 1]}…" : text
  def h(text) = ERB::Util.html_escape(text)

  def draw
    sport = @match.sport.name(@locale)
    place = @match.challenge&.location.presence
    rating = rating_line

    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" width="#{WIDTH}" height="#{HEIGHT}" viewBox="0 0 #{WIDTH} #{HEIGHT}">
        <defs>
          <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stop-color="#4c1d95"/>
            <stop offset="1" stop-color="#7c3aed"/>
          </linearGradient>
        </defs>
        <rect width="#{WIDTH}" height="#{HEIGHT}" fill="url(#bg)"/>
        <g font-family="DejaVu Sans, sans-serif" fill="#ffffff">
          <text x="72" y="104" font-size="44" font-weight="bold">↗ Duel</text>
          <text x="#{WIDTH - 72}" y="104" font-size="30" text-anchor="end" fill-opacity="0.8">#{h(sport)} · #{h(day)}</text>

          <text x="72" y="232" font-size="26" font-weight="bold" letter-spacing="4" fill="#c4b5fd">#{h(I18n.t('share.won'))}</text>
          <text x="72" y="300" font-size="64" font-weight="bold">#{h(fit(name_of(winner)))}</text>
          <text x="72" y="410" font-size="104" font-weight="bold" font-family="DejaVu Sans Mono, monospace">#{h(score)}</text>
          <text x="72" y="470" font-size="34" fill-opacity="0.85">#{h(I18n.t('share.opponent', name: fit(name_of(loser))))}</text>

          #{rating ? %(<text x="72" y="530" font-size="30" font-weight="bold" fill="#{delta.negative? ? '#fecaca' : '#bbf7d0'}">#{h(rating)}</text>) : ''}
          #{place ? %(<text x="#{WIDTH - 72}" y="530" font-size="28" text-anchor="end" fill-opacity="0.8">#{h(fit(place))}</text>) : ''}
          <text x="72" y="#{HEIGHT - 40}" font-size="24" fill-opacity="0.6">#{h(I18n.t('share.tagline'))}</text>
        </g>
      </svg>
    SVG
  end
end
