require "rails_helper"

# Weekend arenas on the site (ADR 0002, PR 4c): Arena#check_in!, #record! and
# the rest, as for the API's /arenas; the list on /league.
RSpec.describe "The site's arenas", type: :request do
  let(:host) { create(:user, first_name: "Ведущий", onboarded_at: 1.day.ago) }
  let(:arena) { create(:arena, host: host, courts_count: 1, name: "Арена субботы") }
  let(:alice) { create(:user, first_name: "Алия", city: "Алматы", onboarded_at: 1.day.ago) }
  let(:bob) { create(:user, first_name: "Бауыржан", city: "Алматы", onboarded_at: 1.day.ago) }

  it "lists the arenas on the league page, the player's city first" do
    create(:arena, name: "Астанинская", city: "Астана", starts_at: 1.hour.ago)
    arena
    sign_in_on_site(alice)

    open_page "/league"
    expect(response.body).to include(%(id="arenas"), "Арена субботы", "Астанинская", %(href="/arenas/#{arena.id}"))
    expect(response.body.index("Арена субботы")).to be < response.body.index("Астанинская")

    open_page "/arenas"
    expect(response).to redirect_to("/league#arenas")
  end

  it "checks a player in, sends them to a court, and lets them take a break" do
    sign_in_on_site(bob)
    post "/arenas/#{arena.id}/check_in", headers: SiteHelpers::TURBO
    sign_in_on_site(alice)
    open_page "/arenas/#{arena.id}"
    expect(response.body).to include("Я на месте", %(data-controller="refresh"))

    post "/arenas/#{arena.id}/check_in", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/arenas/#{arena.id}")
    arena.start!

    open_page "/arenas/#{arena.id}"
    expect(response.body).to include("Корт 1 · соперник — Бауыржан", "на корте")
    expect(response.body).not_to include("Записать")

    patch "/arenas/#{arena.id}/pause", params: { paused: true }, headers: SiteHelpers::TURBO
    expect(arena.players.find_by!(user: alice)).to be_paused
  end

  it "lets only the host start, enter a score as typed, call a game off and finish" do
    [ alice, bob ].each { |u| arena.check_in!(u) }
    sign_in_on_site(alice)
    post "/arenas/#{arena.id}/start", headers: SiteHelpers::TURBO
    expect(flash[:alert]).to eq("Нет доступа")
    expect(arena.reload).to be_status_scheduled

    sign_in_on_site(host)
    open_page "/arenas/#{arena.id}"
    expect(response.body).to include("Вы ведёте эту арену", "Начать арену")
    post "/arenas/#{arena.id}/start", headers: SiteHelpers::TURBO
    game = arena.games.status_playing.first

    open_page "/arenas/#{arena.id}"
    expect(response.body).to include("Записать", "Нет на корте")

    post "/arenas/#{arena.id}/games/#{game.id}/result", params: { score: "шесть" }, headers: SiteHelpers::TURBO
    expect(flash[:alert]).to start_with("Счёт — например")
    post "/arenas/#{arena.id}/games/#{game.id}/result", params: { score: "6:4 3:6 10-8" }, headers: SiteHelpers::TURBO
    expect(game.reload).to be_status_finished
    expect(game.challenge.match.sets).to eq([ [ 6, 4 ], [ 3, 6 ], [ 10, 8 ] ])

    again = arena.games.status_playing.first
    post "/arenas/#{arena.id}/games/#{again.id}/cancel", params: { absent_id: bob.id }, headers: SiteHelpers::TURBO
    expect(again.reload).to be_status_cancelled
    expect(arena.players.find_by!(user: bob)).to be_paused

    patch "/arenas/#{arena.id}/players/#{bob.id}", params: { paused: false }, headers: SiteHelpers::TURBO
    expect(arena.players.find_by!(user: bob)).not_to be_paused

    post "/arenas/#{arena.id}/finish", headers: SiteHelpers::TURBO
    expect(arena.reload).to be_status_finished
    open_page "/arenas/#{arena.id}"
    expect(response.body).to include("Последние результаты")
    expect(response.body).not_to include(%(data-controller="refresh"))
  end
end
