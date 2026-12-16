require "rails_helper"

# Between "accepted" and "played": reminders, "I'll be there", calling a game
# off, and recording that somebody did not come.
RSpec.describe "Turning up", type: :request do
  include ActiveJob::TestHelper

  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user, first_name: "Алия") }
  let(:bob)   { create(:user, first_name: "Бауыржан") }

  def agreed_game(at: 3.days.from_now, accepted_at: Time.current, **attrs)
    create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted,
                       scheduled_for: at, accepted_at: accepted_at, **attrs)
  end

  def act(challenge, action, as:)
    patch "/challenges/#{challenge.id}/#{action}", headers: auth_headers_for(as), as: :json
  end

  describe "reminders" do
    it "are scheduled when a game with a time is accepted" do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport,
                                     scheduled_for: 3.days.from_now)

      expect { act(challenge, :accept, as: bob) }
        .to have_enqueued_job(GameReminderJob).with(challenge.id, "day")
        .and have_enqueued_job(GameReminderJob).with(challenge.id, "soon")
    end

    it "tell both players the day before, once" do
      game = agreed_game(at: 20.hours.from_now, accepted_at: 2.days.ago)

      2.times { GameReminderJob.perform_now(game.id, "day") }

      [ alice, bob ].each do |player|
        reminders = player.notifications.where(kind: :game_reminder)
        expect(reminders.count).to eq 1
        expect(reminders.first.data["reminder"]).to eq "day"
      end
      expect(alice.notifications.last.data["actor_full_name"]).to start_with "Бауыржан"
    end

    it "skip the day-before message for a game agreed inside the last day" do
      game = agreed_game(at: 20.hours.from_now, accepted_at: 1.hour.ago)

      GameReminderJob.perform_now(game.id, "day")

      expect(alice.notifications.where(kind: :game_reminder)).to be_empty
    end

    it "are not sent for a game that was called off" do
      game = agreed_game(at: 20.hours.from_now, accepted_at: 2.days.ago)
      game.update!(status: :cancelled)

      GameReminderJob.perform_now(game.id, "day")

      expect(alice.notifications.where(kind: :game_reminder)).to be_empty
    end

    it "are picked up by the sweep when their job was lost" do
      game = agreed_game(at: 90.minutes.from_now, accepted_at: 2.days.ago)

      swept = OverdueSweepJob.perform_now

      # The day-before one is unsent too, but "tomorrow" on the day is wrong.
      expect(swept[:reminders]).to eq 1
      perform_enqueued_jobs
      expect(game.reload.reminded_soon_at).to be_present
      expect(game.reminded_day_at).to be_nil
      expect(alice.notifications.where(kind: :game_reminder).last.data["reminder"]).to eq "soon"
    end
  end

  describe "I'll be there" do
    it "is recorded per player and tells the other one" do
      game = agreed_game

      act(game, :attend, as: bob)

      expect(response).to have_http_status(:ok)
      expect(json["challenge"]["confirmed"]).to eq("challenger" => false, "opponent" => true)
      expect(alice.notifications.last.kind).to eq "game_attending"
    end

    it "is refused twice, and for a game with no time" do
      game = agreed_game
      act(game, :attend, as: bob)
      act(game, :attend, as: bob)
      expect(response).to have_http_status(:unprocessable_content)

      untimed = create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted)
      act(untimed, :attend, as: alice)
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "calling an agreed game off" do
    it "is open to the player who accepted, not only the one who asked" do
      game = agreed_game

      act(game, :cancel, as: bob)

      expect(response).to have_http_status(:ok)
      expect(game.reload).to be_status_cancelled
      expect(game.cancelled_by).to eq bob
      expect(alice.notifications.last.kind).to eq "challenge_cancelled"
    end

    it "counts as late inside the last day" do
      early = agreed_game(at: 3.days.from_now)
      late  = agreed_game(at: 5.hours.from_now)

      act(early, :cancel, as: bob)
      act(late, :cancel, as: bob)

      expect(early.reload.cancelled_late).to be false
      expect(late.reload.cancelled_late).to be true
    end

    it "still lets only the sender take back a challenge nobody has answered" do
      pending = create(:challenge, challenger: alice, opponent: bob, sport: sport)

      act(pending, :cancel, as: bob)

      expect(response).to have_http_status(:forbidden)
    end

    it "takes the author's own posting down when the author calls its game off" do
      game = create(:open_game, user: bob, sport: sport, status: :filled)
      response_from_alice = agreed_game(open_game: game, at: game.starts_at)

      act(response_from_alice, :cancel, as: bob)

      expect(game.reload).to be_status_withdrawn
    end
  end

  describe "no-shows" do
    it "are recorded by the player who came, after the time, and tell the other" do
      game = agreed_game
      travel_to(game.scheduled_for + 2.hours) do
        act(game, :no_show, as: alice)
      end

      expect(response).to have_http_status(:ok)
      expect(game.reload).to be_status_no_show
      expect(game.no_show_user).to eq bob
      expect(bob.notifications.last.kind).to eq "no_show_reported"
    end

    it "cannot be recorded before the game, or a week after it" do
      game = agreed_game

      act(game, :no_show, as: alice)
      expect(response).to have_http_status(:unprocessable_content)

      travel_to(game.scheduled_for + 8.days) do
        act(game, :no_show, as: alice)
      end
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "cannot be recorded once a match was reported" do
      game = agreed_game
      travel_to(game.scheduled_for + 2.hours) do
        create(:match, challenge: game, sport: sport, player1: alice, player2: bob)
        act(game, :no_show, as: alice)
      end

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  # Moving a game is one player's action (PATCH /schedule). A time the other
  # never agreed to must not let the mover record them as absent — on a
  # ladder that took their place — nor make their call-off a late one.
  describe "a time one player moved" do
    def move(game, to:, as:)
      patch "/challenges/#{game.id}/schedule", params: { challenge: { scheduled_for: to.iso8601 } },
                                               headers: auth_headers_for(as), as: :json
    end

    it "does not let the mover record the other as absent a minute later" do
      game = agreed_game
      move(game, to: 1.minute.from_now, as: alice)
      expect(response).to have_http_status(:ok)

      travel_to(2.minutes.from_now) { act(game, :no_show, as: alice) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq I18n.t("errors.no_show_time_not_agreed")
      expect(game.reload).to be_status_accepted
    end

    it "takes no ladder place by a no-show on a time the defender never agreed to" do
      ladder = create(:ladder, reach: 2)
      [ bob, alice ].each { |u| ladder.join!(u) } # bob 1st, alice 2nd
      game = agreed_game(at: nil, ladder: ladder)
      move(game, to: 10.minutes.from_now, as: alice)

      travel_to(1.hour.from_now) { act(game, :no_show, as: alice) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(ladder.rungs.find_by(user: alice).position).to eq 2
    end

    it "counts once the other said they would be there" do
      game = agreed_game
      move(game, to: 2.hours.from_now, as: alice)
      act(game, :attend, as: bob)

      travel_to(3.hours.from_now) { act(game, :no_show, as: alice) }

      expect(response).to have_http_status(:ok)
      expect(game.reload.no_show_user).to eq bob
    end

    it "counts when the other was told a day ahead, or moved it themselves" do
      told = agreed_game
      move(told, to: 2.days.from_now, as: alice)
      own = agreed_game
      move(own, to: 2.hours.from_now, as: bob)

      travel_to(3.days.from_now) do
        act(told, :no_show, as: alice)
        expect(response).to have_http_status(:ok)
      end
      travel_to(3.hours.from_now) do
        act(own, :no_show, as: alice)
        expect(response).to have_http_status(:ok)
      end
    end

    it "is not a late call-off for the player who did not move it" do
      game = agreed_game
      move(game, to: 3.hours.from_now, as: alice)

      act(game, :cancel, as: bob)

      expect(game.reload).to be_status_cancelled
      expect(game.cancelled_late).to be false
    end

    it "is a late call-off for the player who moved it into the last day" do
      game = agreed_game
      move(game, to: 3.hours.from_now, as: alice)

      act(game, :cancel, as: alice)

      expect(game.reload.cancelled_late).to be true
    end
  end

  describe "turn-up on a profile" do
    it "counts games played and no-shows on either side, and late cancellations" do
      create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :played)
      create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :no_show, no_show_user: bob)
      create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :cancelled,
                         cancelled_by: bob, cancelled_late: true)
      create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :cancelled,
                         cancelled_by: bob, cancelled_late: false)

      expect(bob.turnout).to eq(attended: 1, missed: 2)
      expect(alice.turnout).to eq(attended: 2, missed: 0)

      get "/players/#{bob.id}", headers: auth_headers_for(alice), as: :json
      expect(json["player"]["turnout"]).to eq("attended" => 1, "missed" => 2)
    end
  end
end
