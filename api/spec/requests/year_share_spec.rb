require "rails_helper"

RSpec.describe "Sharing the year in numbers", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:me)  { create(:user, first_name: "Алия", last_name: "Серикова") }
  let(:bob) { create(:user, first_name: "Бауыржан", last_name: "Ахметов") }

  before do
    [ me, bob ].each { |u| u.rating_for(sport).update!(matches_played: 10, rd: 80) }
    m = create(:match, :confirmed, sport: sport, player1: me, player2: bob, winner: me, reporter: me,
                                   played_at: 1.day.ago, score_data: { "sets" => [ [ 6, 3 ], [ 6, 4 ] ] })
    RatingRecalculator.call(m)
  end

  def share(as: me)
    post "/me/recap/share", headers: auth_headers_for(as), as: :json
  end

  it "gives a link and a message, the same each time" do
    share
    first = json["share"]
    expect(first["url"]).to match(%r{/s/y/[A-Za-z0-9]{24}\z})
    expect(first["message"]).to eq "Мой #{Time.zone.today.year} в Duel: матчи — 1, победы — 1"

    share
    expect(json["share"]["url"]).to eq first["url"]
  end

  it "is refused for a year with no matches" do
    share(as: create(:user))
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "serves the page and a 1200×630 picture that names no opponent" do
    share
    path = URI(json["share"]["url"]).path

    get path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('property="og:image"', "Алия Серикова: мой #{Time.zone.today.year} в Duel")

    svg = YearCard.new(RecapShare.last).svg
    expect(svg).to include("Алия Серикова", "МОЙ ГОД В DUEL")
    expect(svg).not_to include("Ахметов")

    get "#{path}/card.png"
    expect(response.media_type).to eq "image/png"
    expect(response.body.b[16, 8].unpack("NN")).to eq [ 1200, 630 ]
  end

  it "goes away when the sharer is suspended" do
    share
    path = URI(json["share"]["url"]).path
    me.suspend!("test")

    get path
    expect(response).to have_http_status(:not_found)
  end
end
