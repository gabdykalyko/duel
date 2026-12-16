require "rails_helper"

RSpec.describe Recap do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:me)    { create(:user) }
  let(:bob)   { create(:user) }
  let(:carol) { create(:user) }

  def rating(u) = u.rating_for(sport)

  def play(opponent, winner:, sets:, at:, where: nil)
    challenge = create(:challenge, challenger: me, opponent: opponent, sport: sport, status: :played, location: where,
                                   proposed_at: at - 1.hour)
    m = create(:match, :confirmed, challenge: challenge, sport: sport, player1: me, player2: opponent,
                                   winner: winner, reporter: me, played_at: at, score_data: { "sets" => sets })
    RatingRecalculator.call(m)
    m
  end

  let(:year) { Time.zone.today.year }
  subject(:recap) { described_class.new(me, year: year, sport: sport).to_h }

  it "is empty for a year with no matches" do
    expect(recap).to eq(year: year, matches: 0)
  end

  it "counts the year's matches, courts, the opponent met most and the longest match" do
    [ me, bob, carol ].each { |u| rating(u).update!(matches_played: 10, rd: 80) }
    play(bob,   winner: me,  sets: [ [ 6, 4 ], [ 7, 6 ] ], at: Time.zone.local(year, 2, 1), where: "Gorky Park")
    play(bob,   winner: bob, sets: [ [ 3, 6 ], [ 6, 7 ] ], at: Time.zone.local(year, 3, 1), where: "Almaty Arena")
    play(carol, winner: me,  sets: [ [ 7, 5 ], [ 6, 7 ], [ 7, 6 ] ], at: Time.zone.local(year, 4, 1), where: "Gorky Park")
    play(carol, winner: me,  sets: [ [ 6, 0 ] ], at: Time.zone.local(year - 1, 12, 1))

    expect(recap).to include(matches: 3, wins: 2, losses: 1, courts: 2)
    expect(recap[:top_opponent]).to include(matches: 2)
    expect(recap[:top_opponent][:user]["id"]).to eq bob.id
    expect(recap[:longest]).to include(games: 38, score: "7:5 6:7 7:6", won: true)
    expect(recap[:rating][:delta]).to be_within(0.011).of(recap[:rating][:to] - recap[:rating][:from])
  end

  it "names the best win over somebody stronger, between calibrated ratings" do
    rating(me).update!(mu: 1400.0, matches_played: 10, rd: 80)
    rating(bob).update!(mu: 1650.0, matches_played: 10, rd: 80)
    play(bob, winner: me, sets: [ [ 6, 4 ] ], at: Time.zone.local(year, 5, 1))

    expect(recap[:best_win]).to include(gap: 0.83)
  end

  it "shows no rating while it is still calibrating" do
    play(bob, winner: me, sets: [ [ 6, 4 ] ], at: Time.zone.local(year, 5, 1))

    expect(recap[:rating]).to be_nil
    expect(recap[:best_win]).to be_nil
  end
end
