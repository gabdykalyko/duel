require "rails_helper"

# The site's ladders and league (ADR 0002, PR 3): forms that call the same
# model methods as the API's /ladders, /league and POST /challenges.
RSpec.describe "The site's ladders and league", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:me) { create(:user, first_name: "Олжас", onboarded_at: 1.day.ago) }

  def player(name)
    create(:user, first_name: name, onboarded_at: 1.day.ago)
  end

  describe "ladders" do
    let(:ladder) { create(:ladder, name: "Лестница ЦСКА", reach: 2) }

    it "lists the ladder, and gets on and off it" do
      ladder.join!(player("Данияр"))
      sign_in_on_site(me)

      open_page "/ladders"
      expect(response.body).to include("Лестница ЦСКА", "Данияр", "Встать на лестницу")

      post "/ladders/#{ladder.id}/rung", headers: SiteHelpers::TURBO
      expect(response).to have_http_status(:see_other)
      expect(ladder.rungs.find_by(user: me).position).to eq 2

      open_page "/ladders"
      expect(response.body).to include("Вы на 2-м месте", "Вызвать")

      delete "/ladders/#{ladder.id}/rung", headers: SiteHelpers::TURBO
      expect(ladder.rungs.find_by(user: me)).to be_nil
    end

    it "goes away and comes back, within the ladder's limits" do
      ladder.join!(me)
      sign_in_on_site(me)

      patch "/ladders/#{ladder.id}/rung", params: { away_days: 14 }, headers: SiteHelpers::TURBO
      expect(ladder.rungs.find_by(user: me).away_until).to be_within(1.minute).of(14.days.from_now)

      patch "/ladders/#{ladder.id}/rung", params: { away_days: 90 }, headers: SiteHelpers::TURBO
      follow_redirect!(headers: SiteHelpers::HTML.dup)
      expect(response.body).to include(I18n.t("errors.ladder_away_days", days: 30))

      patch "/ladders/#{ladder.id}/rung", params: { away_days: 0 }, headers: SiteHelpers::TURBO
      expect(ladder.rungs.find_by(user: me).away_until).to be_nil
    end

    it "challenges somebody above through Challenge.issue, and shows a refusal" do
      top = player("Данияр")
      ladder.join!(top)
      ladder.join!(me)
      sign_in_on_site(me)

      post "/ladders/#{ladder.id}/challenges", params: { opponent_id: top.id }, headers: SiteHelpers::TURBO
      expect(response).to have_http_status(:see_other)
      challenge = Challenge.last
      expect([ challenge.challenger, challenge.opponent, challenge.ladder ]).to eq([ me, top, ladder ])
      expect(top.notifications.last.kind).to eq("challenge_received")

      # Both are busy now: a second one is refused by the ladder's rule.
      post "/ladders/#{ladder.id}/challenges", params: { opponent_id: top.id }, headers: SiteHelpers::TURBO
      follow_redirect!(headers: SiteHelpers::HTML.dup)
      expect(response.body).to include("role=\"alert\"")
      expect(Challenge.count).to eq 1
    end

    it "refuses a challenge between two players who blocked each other" do
      top = player("Данияр")
      ladder.join!(top)
      ladder.join!(me)
      Block.create!(blocker: top, blocked: me)
      sign_in_on_site(me)

      post "/ladders/#{ladder.id}/challenges", params: { opponent_id: top.id }, headers: SiteHelpers::TURBO
      expect(Challenge.count).to eq 0
      follow_redirect!(headers: SiteHelpers::HTML.dup)
      expect(response.body).to include(I18n.t("errors.challenge_blocked"))
    end
  end

  describe "the league" do
    it "signs up and withdraws while registration is open, and not after" do
      season = create(:league_season, name: "Зимний сезон")
      sign_in_on_site(me)

      open_page "/league"
      expect(response.body).to include("Зимний сезон", "Записаться")

      post "/league/seasons/#{season.id}/entry", headers: SiteHelpers::TURBO
      expect(season.entries.where(user: me)).to exist
      open_page "/league"
      expect(response.body).to include("Вы записаны", "Отменить запись")

      season.update!(status: :active)
      delete "/league/seasons/#{season.id}/entry", headers: SiteHelpers::TURBO
      expect(season.entries.where(user: me)).to exist
      follow_redirect!(headers: SiteHelpers::HTML.dup)
      expect(response.body).to include(I18n.t("errors.league_started"))
    end

    it "shows the tables and the viewer's season, and shares it once finished" do
      rival = player("Данияр")
      season = create(:league_season, name: "Осенний сезон", starts_at: 60.days.ago, ends_at: 20.days.ago)
      season.update_columns(status: League::Season.statuses[:finished], finished_at: 17.days.ago)
      division = League::Division.create!(season: season, name: "A", position: 1)
      [ me, rival ].each_with_index do |u, i|
        League::Entry.new(season: season, user: u, division: division, final_place: i + 1).save!(validate: false)
      end
      game = Challenge.new(challenger: me, opponent: rival, sport: sport, league_division: division, status: :played, proposed_at: 35.days.ago)
      game.save!(validate: false)
      create(:match, :confirmed, challenge: game, sport: sport, player1: me, player2: rival, winner: me, reporter: me,
                                 score_data: { "sets" => [ [ 6, 3 ], [ 6, 4 ] ] }, played_at: 30.days.ago)
      sign_in_on_site(me)

      open_page "/league"
      expect(response.body).to include("Осенний сезон", "Дивизион A · ваш", "Данияр", "Ваш сезон", "Поделиться")

      post "/league/seasons/#{season.id}/recap/share", headers: SiteHelpers::TURBO
      share = RecapShare.find_by!(user: me, league_season: season)
      follow_redirect!(headers: SiteHelpers::HTML.dup)
      expect(response.body).to include(share.url, "https://wa.me/?text=", "https://t.me/share/url")
    end
  end
end
