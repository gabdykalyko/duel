require "rails_helper"

# «Кто свободен» on the site (ADR 0002, PR 4): OpenGameFeed, OpenGame#answer
# and #take_down!, as for the API's /open_games.
RSpec.describe "The site's «Кто свободен»", type: :request do
  let(:me) { create(:user, first_name: "Олжас", city: "Алматы", onboarded_at: 1.day.ago) }
  let(:zone) { ActiveSupport::TimeZone["Asia/Almaty"] }

  def player(name, city: "Алматы")
    create(:user, first_name: name, city: city, onboarded_at: 1.day.ago)
  end

  it "shows the feed in the player's city by day, and the player's own postings apart" do
    create(:open_game, user: player("Мадина"), location: "Корты ЦСКА", note: "Корт оплачен")
    create(:open_game, user: player("Астанчанин", city: "Астана"), city: "Астана", location: "Астана Арена")
    create(:open_game, user: me, location: "Almaty Arena", starts_at: 3.days.from_now)
    sign_in_on_site(me)

    open_page "/games"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Мадина", "Корты ЦСКА", "Корт оплачен", "Сыграю", "Ваши заявки", "Снять")
    expect(response.body).not_to include("Астанчанин")

    open_page "/games", params: { city: "" }
    expect(response.body).to include("Астанчанин")
  end

  it "filters by when, by court and by level, and by distance to the court" do
    near = create(:court, name: "Рядом", latitude: 43.25, longitude: 76.93)
    far = create(:court, name: "Далеко", latitude: 43.10, longitude: 76.60)
    # Noon, not "a day from now": an hour past 23:00 is the day after tomorrow.
    noon = (zone.now + 1.day).change(hour: 12)
    create(:open_game, user: player("Ближний"), court: near, location: near.label, starts_at: noon)
    create(:open_game, user: player("Дальний"), court: far, location: far.label, starts_at: noon + 1.hour)
    create(:open_game, user: player("Через неделю"), starts_at: 10.days.from_now)
    sign_in_on_site(me)

    open_page "/games", params: { when: "tomorrow" }
    expect(response.body).to include("Ближний", "Дальний")
    expect(response.body).not_to include("Через неделю")

    open_page "/games", params: { courts: far.id.to_s }
    expect(response.body).to include("Дальний")
    expect(response.body).not_to include("Ближний")

    open_page "/games", params: { near: "43.25,76.93" }
    expect(response.body.index("Ближний")).to be < response.body.index("Дальний")
    expect(response.body).to include("Расстояние — до корта")
  end

  it "posts a game in Kazakhstan's time, and shows the model's refusal" do
    court = create(:court, name: "Корты ЦСКА", district: "Бостандыкский")
    sign_in_on_site(me)
    open_page "/games/new"
    expect(response.body).to include("Опубликовать", %(<option value="#{court.label}">))
    # The 15-minute step counts from min, so min is on a quarter hour or 19:30 would be refused.
    expect(response.body).to match(/min="\d{4}-\d\d-\d\dT\d\d:(00|15|30|45)"/)

    at = (zone.now + 2.days).change(hour: 19, min: 0)
    post "/games", params: { open_game: { starts_at: at.strftime("%Y-%m-%dT%H:%M"), city: "Алматы", location: court.label,
                                          min_level: "3.0", max_level: "", note: "Грунт", rated: "0" } }, headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/games")
    game = me.open_games.last
    expect([ game.starts_at, game.court, game.min_level, game.max_level, game.rated ]).to eq([ at, court, "3.0", nil, false ])

    post "/games", params: { open_game: { starts_at: (zone.now + 30.days).strftime("%Y-%m-%dT%H:%M"), city: "Алматы", location: "X" } },
                   headers: SiteHelpers::TURBO
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include('role="alert"')
  end

  it "answers a posting with a challenge for its time and place, once" do
    author = player("Мадина")
    game = create(:open_game, user: author, location: "Корты ЦСКА")
    sign_in_on_site(me)

    post "/games/#{game.id}/responses", params: { message: "Возьму мячи" }, headers: SiteHelpers::TURBO
    challenge = Challenge.last
    expect([ challenge.challenger, challenge.opponent, challenge.open_game, challenge.message ]).to eq([ me, author, game, "Возьму мячи" ])
    expect(author.notifications.last.kind).to eq("open_game_responded")

    post "/games/#{game.id}/responses", headers: SiteHelpers::TURBO
    follow_redirect!(headers: SiteHelpers::HTML.dup)
    expect(response.body).to include(I18n.t("errors.already_responded"))
    expect(response.body).to include("Вы откликнулись")
  end

  it "takes one's own posting down, telling those who answered, and nobody else's" do
    game = create(:open_game, user: me)
    other = create(:open_game, user: player("Мадина"))
    responder = player("Арман")
    game.answer(responder)
    sign_in_on_site(me)

    patch "/games/#{other.id}/withdraw", headers: SiteHelpers::TURBO
    expect(response).to have_http_status(:not_found)
    expect(other.reload).to be_status_open

    patch "/games/#{game.id}/withdraw", headers: SiteHelpers::TURBO
    expect(game.reload).to be_status_withdrawn
    expect(responder.notifications.last.kind).to eq("open_game_closed")
  end

  it "is still the API's for a JSON call" do
    create(:open_game, user: player("Мадина"))
    get "/open_games", headers: auth_headers_for(me), as: :json
    expect(json["open_games"].size).to eq 1
  end
end
