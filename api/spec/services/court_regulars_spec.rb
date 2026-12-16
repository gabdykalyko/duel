require "rails_helper"

RSpec.describe CourtRegulars do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:arena) { create(:court, name: "Almaty Arena") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let(:carl)  { create(:user) }

  # A game agreed on a court and played there, confirmed, ratings run.
  def play(a, b, court: arena, at: 1.day.ago, status: :confirmed)
    challenge = create(:challenge, challenger: a, opponent: b, sport: sport, location: court.name, status: :played,
                                   proposed_at: at - 1.hour)
    match = create(:match, sport: sport, challenge: challenge, player1: a, player2: b, played_at: at,
                           status: status, confirmed_at: (Time.current if status == :confirmed))
    RatingRecalculator.call(match)
    match
  end

  def regular_notes(user)
    user.notifications.kind_milestone.select { |n| n.data["milestone"] == "court_regular" }
  end

  it "makes whoever played the most matches on a court its regular, from the third" do
    play(alice, bob)
    play(alice, bob)
    expect(described_class.holders[arena.id]).to be_nil

    play(alice, carl)
    holder = described_class.holders[arena.id]
    expect(holder.user_id).to eq alice.id
    expect(holder.matches).to eq 3
    expect(described_class.as_json(alice)).to eq [ { court_id: arena.id, label: arena.label, matches: 3 } ]
    expect(described_class.of(bob)).to be_empty
  end

  it "counts only confirmed matches from the last 90 days" do
    play(alice, bob, at: 100.days.ago)
    play(alice, bob, status: :disputed)
    play(alice, bob, status: :voided)
    play(alice, bob)
    play(alice, bob)

    expect(described_class.holders[arena.id]).to be_nil
  end

  it "gives a tie to whoever played there last" do
    2.times { play(alice, bob, at: 5.days.ago) }
    play(alice, carl, at: 4.days.ago)
    play(bob, carl, at: 1.day.ago)

    # alice 3, bob 3 — bob was there more recently
    expect(described_class.holders[arena.id].user_id).to eq bob.id
  end

  it "passes over players hidden from the leaderboard, suspended or deleted" do
    3.times { play(alice, bob) }
    alice.update!(show_in_leaderboard: false)

    expect(described_class.holders[arena.id].user_id).to eq bob.id
    bob.update!(suspended_at: Time.current)
    expect(described_class.holders[arena.id]).to be_nil
  end

  it "tells a player once per court, the first time a match makes them its regular" do
    play(alice, bob)
    play(alice, carl)
    expect(regular_notes(alice)).to be_empty

    play(alice, bob)
    play(alice, bob)

    notes = regular_notes(alice)
    expect(notes.size).to eq 1
    expect(notes.first.data).to include("court_id" => arena.id, "court_label" => arena.label, "matches" => 3)
    expect(regular_notes(bob)).to be_empty
  end

  it "says nothing about matches on a place that is not a listed court" do
    3.times do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport, location: "Во дворе", status: :played)
      RatingRecalculator.call(create(:match, :confirmed, sport: sport, challenge: challenge, player1: alice, player2: bob))
    end

    expect(regular_notes(alice)).to be_empty
    expect(described_class.of(alice)).to be_empty
  end
end
