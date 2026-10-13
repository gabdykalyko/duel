# The picture behind a shared "year in numbers" link: 1200×630 like MatchCard.
# Only the sharer's own numbers — no opponent is named on a public card.
class YearCard
  WIDTH = MatchCard::WIDTH
  HEIGHT = MatchCard::HEIGHT

  def initialize(share)
    @share = share
    @user = share.user
    @locale = User::AVAILABLE_LOCALES.include?(@user.locale) ? @user.locale : "ru"
    @recap = Recap.new(@user, year: share.year, sport: Sport.find_by!(slug: "tennis")).to_h
  end

  attr_reader :recap

  def locale = @locale
  def png = SvgRaster.png(svg)
  def svg = I18n.with_locale(@locale) { draw }

  def title
    I18n.with_locale(@locale) { I18n.t("share_year.title", name: name, year: @share.year) }
  end

  def description
    I18n.with_locale(@locale) do
      I18n.t("share_year.description", matches: @recap[:matches], wins: @recap[:wins].to_i)
    end
  end

  def message
    I18n.with_locale(@locale) do
      I18n.t("share_year.message", year: @share.year, matches: @recap[:matches], wins: @recap[:wins].to_i)
    end
  end

  private

  def name = PublicUserSerializer.new(@user).serializable_hash["full_name"] || "—"
  def h(text) = ERB::Util.html_escape(text)
  def signed(n) = n.negative? ? "−#{n.abs}" : "+#{n}"

  def stats
    list = [
      [ @recap[:matches], I18n.t("share_year.matches") ],
      [ "#{@recap[:wins]}–#{@recap[:losses]}", I18n.t("share_year.record") ]
    ]
    list << [ signed(@recap[:rating][:delta]), I18n.t("share_year.rating") ] if @recap[:rating]
    list << [ @recap[:courts], I18n.t("share_year.courts") ] if @recap[:courts].to_i.positive?
    list
  end

  def lines
    out = []
    out << I18n.t("share_year.best_win", gap: @recap[:best_win][:gap]) if @recap[:best_win]
    out << I18n.t("share_year.longest", score: @recap[:longest][:score]) if @recap[:longest]
    out
  end

  def draw
    col = (WIDTH - 144) / [ stats.size, 1 ].max
    stat_svg = stats.each_with_index.map do |(value, label), i|
      x = 72 + i * col
      %(<text x="#{x}" y="410" font-size="88" font-weight="bold">#{h(value)}</text>) +
        %(<text x="#{x}" y="450" font-size="22" fill-opacity="0.75">#{h(label)}</text>)
    end.join
    line_svg = lines.each_with_index.map do |line, i|
      %(<text x="72" y="#{512 + i * 40}" font-size="28" fill="#ddd6fe">#{h(line)}</text>)
    end.join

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
          <text x="#{WIDTH - 72}" y="104" font-size="44" font-weight="bold" text-anchor="end" fill-opacity="0.85">#{@share.year}</text>
          <text x="72" y="210" font-size="26" font-weight="bold" letter-spacing="4" fill="#c4b5fd">#{h(I18n.t('share_year.label'))}</text>
          <text x="72" y="276" font-size="60" font-weight="bold">#{h(name)}</text>
          #{stat_svg}
          #{line_svg}
        </g>
      </svg>
    SVG
  end
end
