require "rails_helper"

# The site's rating and player card (ADR 0002, PR 3): the same Leaderboard
# and PlayerCard as GET /players, drawn as pages.
RSpec.describe "The site's rating", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:me) { ranked("Олжас", 1600, city: "Алматы") }

  def ranked(name, mu, city: "Алматы", **attrs)
    create(:user, first_name: name, city: city, onboarded_at: 1.day.ago, **attrs)
      .tap { |u| u.rating_for(sport).update!(mu: mu, rd: 80, matches_played: 8) }
  end

  describe "/rating" do
    it "shows the podium, the table and where the viewer stands" do
      top = ranked("Данияр", 1800)
      ranked("Айгуль", 1700)
      ranked("Тимур", 1650)
      ranked("Мадина", 1550)
      sign_in_on_site(me)

      open_page "/rating"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Чемпион", "Данияр", "Мадина", %(href="/players/#{top.id}"))
      # Fourth of five; Тимур is one place up, Мадина right behind.
      expect(response.body).to include("до #3 не хватает", "Мадина догоняет вас")
      expect(response.headers["X-Robots-Tag"]).to eq("noindex, nofollow")
    end

    it "filters by city and lists the players still calibrating apart" do
      ranked("Астанчанин", 1700, city: "Астана")
      create(:user, first_name: "Новичок", city: "Алматы").rating_for(sport).update!(matches_played: 2)
      sign_in_on_site(me)

      open_page "/rating", params: { city: "Астана" }
      expect(response.body).to include("Астанчанин")
      expect(response.body).not_to include(%(href="/players/#{me.id}"))

      open_page "/rating", params: { standing: "calibrating" }
      expect(response.body).to include("Новичок", "Им осталось несколько матчей")
      expect(response.body).not_to include("Астанчанин")
    end

    it "leaves out a player blocked either way, as the API does" do
      blocked = ranked("Скрытый", 1700)
      Block.create!(blocker: blocked, blocked: me)
      sign_in_on_site(me)

      open_page "/rating"
      expect(response.body).not_to include("Скрытый")
    end

    it "is in Kazakh for a Kazakh-speaking player" do
      me.update!(locale: "kk")
      sign_in_on_site(me)
      open_page "/rating"
      expect(response.body).to include('<html lang="kk">', "Барлығы")
      open_page "/rating/how"
      expect(response.body).to include(I18n.t("app.rating.title", locale: :kk))
    end

    it "explains how the rating works" do
      sign_in_on_site(me)
      open_page "/rating/how"
      expect(response.body).to include("Glicko-2", "Почему сначала нет числа")
    end

    it "is still the API's for a JSON call" do
      get "/players", headers: auth_headers_for(me), as: :json
      expect(json["players"].first["user"]["id"]).to eq me.id
    end
  end

  describe "/players/:id" do
    it "shows the card, the phone only through the one door" do
      other = ranked("Айгуль", 1650, phone: "+77011234567", show_phone_to_opponents: true)
      sign_in_on_site(me)

      open_page "/players/#{other.id}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Айгуль", "Надёжность рейтинга", "Ваш шанс на победу")
      expect(response.body).not_to include("+77011234567")

      create(:match, :confirmed, sport: sport, player1: me, player2: other, winner: me, reporter: me)
      open_page "/players/#{other.id}"
      expect(response.body).to include("+77011234567")
    end

    it "answers as though the player is not there when one blocked the other" do
      other = ranked("Айгуль", 1650)
      Block.create!(blocker: me, blocked: other)
      sign_in_on_site(me)

      open_page "/players/#{other.id}"
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Игрок не найден")
    end

    it "is still the API's for a JSON call" do
      other = ranked("Айгуль", 1650)
      get "/players/#{other.id}", headers: auth_headers_for(me), as: :json
      expect(json["player"]["user"]["id"]).to eq other.id
    end
  end
end
