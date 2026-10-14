require "rails_helper"

RSpec.describe "A league season in numbers", type: :request do
  let(:sport)  { Sport.find_by!(slug: "tennis") }
  let(:season) { create(:league_season, name: "Осень 2026", division_size: 3) }
  let(:me)     { create(:user, first_name: "Алия", last_name: "Серикова") }
  let(:bob)    { create(:user, first_name: "Бауыржан", last_name: "Ахметов") }
  let(:carl)   { create(:user) }
  let(:outsider) { create(:user) }

  before do
    [ me, bob, carl ].each { |u| season.entries.create!(user: u) }
    season.split!
    season.start!
    play(me, bob, winner: me)
    play(me, carl, winner: carl)
    # A friendly outside the league in the same weeks does not count.
    create(:match, :confirmed, sport: sport, player1: me, player2: outsider, winner: me)
  end

  def play(a, b, winner:)
    challenge = Challenge.where(league_division_id: season.divisions.select(:id))
                         .where(challenger: [ a, b ], opponent: [ a, b ]).first
    create(:match, :confirmed, challenge: challenge, sport: sport, player1: challenge.challenger,
                               player2: challenge.opponent, winner: winner, score_data: { "sets" => [ [ 6, 3 ], [ 6, 4 ] ] })
    challenge.update!(status: :played)
  end

  def recap(as: me) = get("/league/seasons/#{season.id}/recap", headers: auth_headers_for(as), as: :json)
  def share(as: me) = post("/league/seasons/#{season.id}/recap/share", headers: auth_headers_for(as), as: :json)

  it "counts only that season's matches in the player's division, and where they stand" do
    recap

    expect(json["recap"]).to include("matches" => 2, "wins" => 1, "losses" => 1)
    expect(json["recap"]["season"]).to include("name" => "Осень 2026", "division" => "A", "players" => 3, "status" => "active")
    expect(json["recap"]["season"]["place"]).to be_between(1, 3)
  end

  it "is nobody else's business" do
    recap(as: outsider)
    expect(response).to have_http_status(:not_found)
  end

  it "is shared once the season is over, with the final place on the card and no opponent named" do
    share
    expect(response).to have_http_status(:unprocessable_content)

    season.finish!(force: true)
    place = season.entries.find_by!(user: me).final_place

    share
    first = json["share"]
    expect(first["message"]).to eq "Мой сезон «Осень 2026» в лиге Duel: место #{place} из 3, победы — 1"

    share
    expect(json["share"]["url"]).to eq first["url"]

    get URI(first["url"]).path
    expect(response.body).to include("Алия Серикова: сезон «Осень 2026» в Duel")

    svg = YearCard.new(RecapShare.find_by!(league_season: season)).svg
    expect(svg).to include("СЕЗОН ЛИГИ · ДИВИЗИОН A", "#{place}/3", "Осень 2026")
    expect(svg).not_to include("Ахметов")
  end

  it "keeps the year's link apart from the season's" do
    season.finish!(force: true)
    share
    season_url = json["share"]["url"]

    post "/me/recap/share", headers: auth_headers_for(me), as: :json
    expect(json["share"]["url"]).not_to eq season_url
    expect(json["share"]["message"]).to include "матчи — 3"
  end
end
