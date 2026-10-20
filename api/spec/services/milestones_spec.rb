require "rails_helper"

RSpec.describe Milestones do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  def rating(u) = u.rating_for(sport)

  def play(winner:, at: 1.hour.ago)
    match = create(:match, :confirmed, sport: sport, player1: alice, player2: bob,
                                       winner: winner, reporter: alice, played_at: at)
    RatingRecalculator.call(match)
    match
  end

  def milestones(user) = user.notifications.kind_milestone.map { |n| n.data["milestone"] }

  it "greets both players after their first match, once — and calls no win between two newcomers an upset" do
    play(winner: alice)
    play(winner: bob)

    expect(milestones(alice)).to eq [ "first_match" ]
    expect(milestones(bob)).to eq [ "first_match" ]
  end

  it "announces the end of calibration with the score that is now public" do
    rating(alice).update!(matches_played: Rating::PROVISIONAL_AFTER - 1)
    play(winner: alice)

    note = alice.notifications.kind_milestone.find { |n| n.data["milestone"] == "calibrated" }
    expect(note.data["score"]).to eq Ntrp.scale(rating(alice).reload.mu)
  end

  it "marks the tenth match" do
    rating(alice).update!(matches_played: 9)
    play(winner: bob)

    expect(milestones(alice)).to include "tenth_match"
  end

  it "celebrates a first win over somebody clearly stronger, but not an expected one" do
    rating(alice).update!(mu: 1400.0, matches_played: 20)
    rating(bob).update!(mu: 1600.0, matches_played: 20)
    play(winner: alice)

    upset = alice.notifications.kind_milestone.find { |n| n.data["milestone"] == "upset" }
    expect(upset.data["gap"]).to eq 0.67
    expect(milestones(bob)).not_to include "upset"
  end

  it "welcomes a player back after a long break, and not after a short one" do
    rating(alice).update!(matches_played: 20, last_rated_at: 45.days.ago)
    rating(bob).update!(matches_played: 20, last_rated_at: 3.days.ago)
    play(winner: bob)

    back = alice.notifications.kind_milestone.find { |n| n.data["milestone"] == "welcome_back" }
    expect(back.data["days"]).to be >= 44
    expect(milestones(bob)).not_to include "welcome_back"
  end

  it "says nothing about a match the gap cap froze" do
    rating(alice).update!(mu: 1400.0)
    rating(bob).update!(mu: 1900.0)
    play(winner: alice)

    expect(alice.notifications.kind_milestone).to be_empty
  end
end
