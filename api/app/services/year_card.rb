# The picture behind a shared "year in numbers" link: 1200×630 like MatchCard.
# Only the sharer's own numbers — no opponent is named on a public card.
# A share with a league season draws that season instead: the place first.
class YearCard
  WIDTH = MatchCard::WIDTH
  HEIGHT = MatchCard::HEIGHT

  def initialize(share)
    @share = share
    @user = share.user
    @locale = User::AVAILABLE_LOCALES.include?(@user.locale) ? @user.locale : "ru"
    @season = share.league_season
    @recap = Recap.new(@user, year: share.year, season: @season, sport: Sport.find_by!(slug: "tennis")).to_h
  end

  attr_reader :recap, :share

  def locale = @locale
  def png = SvgRaster.png(svg)
  def svg = I18n.with_locale(@locale) { draw }

  def title
    I18n.with_locale(@locale) { I18n.t("#{scope}.title", name: name, year: @share.year, season: @season&.name) }
  end

  def description
    I18n.with_locale(@locale) { I18n.t("#{scope}.description", **numbers) }
  end

  def message
    I18n.with_locale(@locale) { I18n.t("#{scope}.message", year: @share.year, **numbers) }
  end

  private

  def scope = @season ? "share_season" : "share_year"
  def place = @recap.dig(:season, :place)

  def numbers
    { matches: @recap[:matches], wins: @recap[:wins].to_i, season: @season&.name,
      place: place, players: @recap.dig(:season, :players), division: @recap.dig(:season, :division) }
  end

  def name = PublicUserSerializer.new(@user).serializable_hash["full_name"] || "—"
  def h(text) = ERB::Util.html_escape(text)
  def signed(n) = Ntrp.signed(n)

  def stats
    list = []
    list << [ "#{place}/#{@recap[:season][:players]}", I18n.t("share_season.place") ] if @season && place
    list += [
      [ @recap[:matches], I18n.t("share_year.matches") ],
      [ "#{@recap[:wins]}–#{@recap[:losses]}", I18n.t("share_year.record") ]
    ]
    list << [ signed(@recap[:rating][:delta]), I18n.t("share_year.rating") ] if @recap[:rating]
    list << [ @recap[:courts], I18n.t("share_year.courts") ] if @recap[:courts].to_i.positive? && list.size < 4
    list
  end

  def lines
    out = []
    out << I18n.t("share_year.best_win", gap: format("%.2f", @recap[:best_win][:gap])) if @recap[:best_win]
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
      %(<text x="72" y="#{512 + i * 40}" font-size="28" fill="#fde3d8">#{h(line)}</text>)
    end.join

    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" width="#{WIDTH}" height="#{HEIGHT}" viewBox="0 0 #{WIDTH} #{HEIGHT}">
        <defs>
          <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stop-color="#5c2410"/>
            <stop offset="1" stop-color="#a54a28"/>
          </linearGradient>
        </defs>
        <rect width="#{WIDTH}" height="#{HEIGHT}" fill="url(#bg)"/>
        <g font-family="DejaVu Sans, sans-serif" fill="#ffffff">
          <text x="72" y="104" font-size="44" font-weight="bold">↗ Duel</text>
          <text x="#{WIDTH - 72}" y="104" font-size="44" font-weight="bold" text-anchor="end" fill-opacity="0.85">#{h(@season ? @season.name.truncate(24) : @share.year)}</text>
          <text x="72" y="210" font-size="26" font-weight="bold" letter-spacing="4" fill="#f6c9b5">#{h(I18n.t("#{scope}.label", division: @recap.dig(:season, :division)))}</text>
          <text x="72" y="276" font-size="60" font-weight="bold">#{h(name)}</text>
          #{stat_svg}
          #{line_svg}
        </g>
      </svg>
    SVG
  end
end
