require "rails_helper"

# «Игры» on the site (ADR 0002, PR 4b): the viewer's challenges and results,
# through Challenge#accept_by! and the rest and Match.report and the rest, as
# for the API's /challenges and /matches; and challenging from a player's card
# through Challenge.issue.
RSpec.describe "The site's «Игры»", type: :request do
  let(:tennis) { Sport.find_by!(slug: "tennis") }
  let(:me) { create(:user, first_name: "Олжас", city: "Алматы", onboarded_at: 1.day.ago) }
  let(:zone) { ActiveSupport::TimeZone["Asia/Almaty"] }

  def player(name)
    create(:user, first_name: name, city: "Алматы", onboarded_at: 1.day.ago)
  end

  def challenge(**attrs)
    create(:challenge, sport: tennis, **attrs)
  end

  it "lists the games by whose move it is, with what can be done now" do
    asked = challenge(challenger: player("Мадина"), opponent: me, message: "Сыграем в субботу?")
    challenge(challenger: me, opponent: player("Ерлан"))
    played = challenge(challenger: me, opponent: player("Данияр"), status: :played)
    create(:match, :confirmed, sport: tennis, challenge: played, player1: me, player2: played.opponent, winner: me, reporter: me)
    sign_in_on_site(me)

    open_page "/challenges"
    expect(response).to have_http_status(:ok)
    body = response.body
    expect(body).to include("Ваш ход · 1", "Ход соперника · 1", "Завершённые · 1", "Сыграем в субботу?",
                            "Принять", "Отклонить", "Ждём ответа соперника", "Победа: Олжас", "6-4 · 6-3", "Поделиться",
                            "Сыграли бы с этим соперником ещё раз?")
    expect(body.index("Мадина")).to be < body.index("Ерлан")
    expect(body.index("Ерлан")).to be < body.index("Данияр")
    expect(body).to include(%(id="challenge-#{asked.id}"))
    # For a screen reader: one level-one heading on a phone too, and the
    # avatar does not repeat the name's link without a name.
    page = Nokogiri::HTML5(body)
    expect(page.css("h1").flat_map { |h| h["class"].split }).to include("max-lg:sr-only").and satisfy { |c| !c.include?("hidden") }
    links = page.css(%(article a[href="/players/#{asked.challenger_id}"]))
    expect(links.map { |l| l["aria-hidden"] }).to eq([ "true", nil ])
  end

  it "offers «no-show» only for a time the other player agreed to, and says when ratings stayed for a repeat pair" do
    other = player("Мадина")
    moved = challenge(challenger: me, opponent: other, status: :accepted, accepted_at: 2.days.ago,
                      scheduled_for: 1.hour.from_now, time_set_by: me, time_set_at: Time.current)
    agreed = challenge(challenger: me, opponent: player("Ерлан"), status: :accepted, accepted_at: 2.days.ago,
                       scheduled_for: 1.hour.from_now)
    played = challenge(challenger: me, opponent: player("Данияр"), status: :played)
    create(:match, :confirmed, sport: tennis, challenge: played, player1: me, player2: played.opponent,
                               winner: me, reporter: me, rating_outcome: :skipped_repeat)
    travel 2.hours
    sign_in_on_site(me)

    open_page "/challenges"

    no_show = I18n.t("app.challenges.no_show", locale: :ru)
    expect(response.body).to include(%(action="/challenges/#{agreed.id}/no_show"))
    expect(response.body).not_to include(%(action="/challenges/#{moved.id}/no_show"))
    expect(response.body).to include(no_show)
    expect(response.body).to include(I18n.t("app.matches.rating_repeat", count: 3, locale: :ru))
  end

  it "accepts, sets the time in Almaty's clock, says «I'll be there», and refuses what is not the player's to do" do
    asked = challenge(challenger: player("Мадина"), opponent: me)
    sent = challenge(challenger: me, opponent: player("Ерлан"))
    sign_in_on_site(me)

    post "/challenges/#{sent.id}/accept", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/challenges#challenge-#{sent.id}")
    expect(flash[:alert]).to eq("Нет доступа")
    expect(sent.reload).to be_status_pending

    post "/challenges/#{asked.id}/accept", headers: SiteHelpers::TURBO
    expect(asked.reload).to be_status_accepted
    expect(Notification.where(user: asked.challenger, kind: :challenge_accepted)).to exist

    at = (zone.now + 2.days).change(hour: 19, min: 30)
    patch "/challenges/#{asked.id}/schedule", params: { scheduled_for: at.strftime("%Y-%m-%dT%H:%M"), location: "Корты ЦСКА" },
                                              headers: SiteHelpers::TURBO
    expect(asked.reload.scheduled_for).to eq(at)
    expect(asked.location).to eq("Корты ЦСКА")

    patch "/challenges/#{asked.id}/schedule", params: { scheduled_for: "" }, headers: SiteHelpers::TURBO
    expect(flash[:alert]).to be_present

    post "/challenges/#{asked.id}/attend", headers: SiteHelpers::TURBO
    expect(asked.reload.confirmed_by?(me)).to be(true)

    open_page "/challenges"
    expect(response.body).to include("Вы подтвердили, что придёте", "Изменить время", "Корты ЦСКА")
  end

  it "declines and calls off, and asks before a late cancellation" do
    asked = challenge(challenger: player("Мадина"), opponent: me)
    soon = challenge(challenger: player("Ерлан"), opponent: me, status: :accepted, accepted_at: 1.day.ago,
                     scheduled_for: 3.hours.from_now)
    sign_in_on_site(me)

    open_page "/challenges"
    expect(response.body).to include(CGI.escapeHTML("До игры меньше суток"))

    post "/challenges/#{asked.id}/decline", headers: SiteHelpers::TURBO
    expect(asked.reload).to be_status_declined
    post "/challenges/#{soon.id}/cancel", headers: SiteHelpers::TURBO
    expect(soon.reload).to have_attributes(status: "cancelled", cancelled_late: true, cancelled_by_id: me.id)
  end

  it "records a result, which the other player confirms; a bad score is refused with a sentence" do
    other = player("Мадина")
    game = challenge(challenger: me, opponent: other, status: :accepted, accepted_at: 1.day.ago)
    sign_in_on_site(me)

    post "/challenges/#{game.id}/matches", params: { winner_id: me.id, sets: { "0" => { a: "6", b: "x" } } }, headers: SiteHelpers::TURBO
    expect(flash[:alert]).to eq("Укажите счёт хотя бы одного сета целыми числами")
    expect(Match.count).to eq(0)

    post "/challenges/#{game.id}/matches", headers: SiteHelpers::TURBO,
                                           params: { winner_id: me.id, sets: { "0" => { a: "6", b: "3" }, "1" => { a: "7", b: "5" }, "2" => { a: "", b: "" } } }
    match = Match.last
    expect(match).to have_attributes(winner_id: me.id, reporter_id: me.id, score_data: { "sets" => [ [ 6, 3 ], [ 7, 5 ] ] })
    expect(game.reload).to be_status_played

    post "/matches/#{match.id}/confirm", headers: SiteHelpers::TURBO
    expect(flash[:alert]).to eq("Нет доступа")

    sign_in_on_site(other)
    open_page "/challenges"
    expect(response.body).to include("Подтвердите или оспорьте результат", "Оспорить")
    post "/matches/#{match.id}/confirm", headers: SiteHelpers::TURBO
    expect(match.reload).to be_status_confirmed
  end

  it "opens the result form empty, and saves nothing without a winner and a score" do
    game = challenge(challenger: me, opponent: player("Мадина"), status: :accepted, accepted_at: 1.day.ago)
    sign_in_on_site(me)

    open_page "/challenges"

    form = Nokogiri::HTML5(response.body).at_css(%(form[action="/challenges/#{game.id}/matches"]))
    expect(form.css('input[type="number"]').map { |i| i["value"].to_s }.uniq).to eq([ "" ])
    expect(form.css('input[type="number"][required]').map { |i| i["name"] }).to eq([ "sets[0][a]", "sets[0][b]" ])
    expect(form.css('input[type="radio"][checked]')).to be_empty
    expect(form.css('input[type="number"]').first(2).map { |i| i["aria-label"] })
      .to eq([ "Сет 1 · #{me.full_name}", "Сет 1 · #{game.opponent.full_name}" ])

    blank = { "0" => { a: "", b: "" } }
    expect { post "/challenges/#{game.id}/matches", params: { winner_id: me.id, sets: blank }, headers: SiteHelpers::HTML }
      .not_to change(Match, :count)
    expect { post "/challenges/#{game.id}/matches", params: { sets: { "0" => { a: "6", b: "4" } } }, headers: SiteHelpers::HTML }
      .not_to change(Match, :count)
  end

  it "disputes, lets the reporter correct once, then shares and remembers «again»" do
    other = player("Мадина")
    game = challenge(challenger: me, opponent: other, status: :played)
    match = create(:match, sport: tennis, challenge: game, player1: me, player2: other, winner: other, reporter: other)
    sign_in_on_site(me)

    post "/matches/#{match.id}/dispute", headers: SiteHelpers::TURBO
    expect(match.reload).to be_status_disputed

    sign_in_on_site(other)
    open_page "/challenges"
    expect(response.body).to include("Исправить счёт")
    patch "/matches/#{match.id}/correct", params: { winner_id: me.id, sets: { "0" => { a: "4", b: "6" } } }, headers: SiteHelpers::TURBO
    expect(match.reload).to have_attributes(status: "reported", winner_id: me.id)

    match.update!(status: :confirmed, confirmed_at: Time.current)
    post "/matches/#{match.id}/share", headers: SiteHelpers::TURBO
    follow_redirect!(headers: SiteHelpers::HTML.dup)
    expect(response.body).to include("wa.me", MatchShare.find_by!(match: match, user: other).url)

    post "/matches/#{match.id}/feedback", params: { again: "false" }, headers: SiteHelpers::TURBO
    expect(match.feedbacks.find_by!(user: other).again).to be(false)
  end

  it "challenges from a player's card, in Almaty's clock, and shows the form again when refused" do
    court = create(:court, name: "Корты ЦСКА")
    opponent = player("Мадина")
    sign_in_on_site(me)

    open_page "/players/#{opponent.id}"
    expect(response.body).to include("Вызвать", "Отправить", %(<option value="#{court.label}">))

    at = (zone.now + 3.days).change(hour: 18, min: 0)
    post "/players/#{opponent.id}/challenges", headers: SiteHelpers::TURBO,
                                               params: { scheduled_for: at.strftime("%Y-%m-%dT%H:%M"), location: court.label, message: "Сыграем?", rated: "0" }
    expect(response).to redirect_to("/players/#{opponent.id}")
    expect(flash[:notice]).to eq("Вызов отправлен")
    sent = me.challenges_sent.last
    expect(sent).to have_attributes(opponent_id: opponent.id, scheduled_for: at, location: court.label, message: "Сыграем?", rated: false)
    expect(Notification.where(user: opponent, kind: :challenge_received)).to exist

    post "/players/#{opponent.id}/challenges", params: { scheduled_for: (zone.now - 1.day).strftime("%Y-%m-%dT%H:%M"), location: "Где-то" },
                                               headers: SiteHelpers::TURBO
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Где-то", "role=\"alert\"")

    form = Nokogiri::HTML5(response.body)
    expect(form.at_css('input[name="scheduled_for"][required]')).to be_present
    expect(response.body).to include("Необязательно: договоритесь в чате.")
    expect { post "/players/#{opponent.id}/challenges", params: { location: "Где-то" }, headers: SiteHelpers::TURBO }
      .not_to change(Challenge, :count)
    expect(response.body).to include("укажите день и час")
  end

  it "refuses a challenge to a player one has blocked, and a challenge that is not the viewer's is not found" do
    blocked = player("Заблокирован")
    create(:block, blocker: me, blocked: blocked)
    strangers = challenge(challenger: player("А"), opponent: player("Б"))
    sign_in_on_site(me)

    post "/players/#{blocked.id}/challenges", params: { location: "Корт" }, headers: SiteHelpers::TURBO
    expect(me.challenges_sent).to be_empty

    post "/challenges/#{strangers.id}/accept", headers: SiteHelpers::TURBO
    expect(response).to have_http_status(:not_found)
  end
end
