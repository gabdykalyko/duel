require "rails_helper"

RSpec.describe Match, type: :model do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let(:carol) { create(:user) }

  def build_match(**overrides)
    build(:match, { sport: sport, player1: alice, player2: bob, winner: alice, reporter: alice }.merge(overrides))
  end

  it "has a valid factory" do
    expect(build(:match)).to be_valid
  end

  describe "participants" do
    it "rejects a winner who did not play" do
      match = build_match(winner: carol)

      expect(match).to be_invalid
      expect(match.errors).to be_of_kind(:winner, :must_be_a_player)
    end

    it "rejects a reporter who did not play" do
      match = build_match(reporter: carol)

      expect(match).to be_invalid
      expect(match.errors[:reporter]).to be_present
    end

    it "rejects a player playing themselves" do
      match = build_match(player2: alice)

      expect(match).to be_invalid
      expect(match.errors[:player2]).to be_present
    end

    it "renders validation messages in the request locale rather than an i18n miss" do
      match = build_match(winner: carol)
      match.valid?

      expect(match.errors.full_messages.join).not_to include("Translation missing")
    end
  end

  describe "score_data" do
    it "accepts a list of sets" do
      expect(build_match(score_data: { "sets" => [ [ 6, 4 ] ] })).to be_valid
    end

    it "rejects an empty hash" do
      match = build_match(score_data: {})

      expect(match).to be_invalid
      expect(match.errors[:score_data]).to be_present
    end

    # The web form produces this when every set row is left blank.
    it "rejects a hash whose only key is an empty list of sets" do
      expect(build_match(score_data: { "sets" => [] })).to be_invalid
    end

    # parseInt("") is NaN, which serialises to null over JSON.
    it "rejects sets with missing game counts" do
      expect(build_match(score_data: { "sets" => [ [ nil, nil ] ] })).to be_invalid
    end

    it "rejects negative and non-integer game counts" do
      expect(build_match(score_data: { "sets" => [ [ -1, 4 ] ] })).to be_invalid
      expect(build_match(score_data: { "sets" => [ [ "6", "4" ] ] })).to be_invalid
    end

    it "rejects a set that is not a pair" do
      expect(build_match(score_data: { "sets" => [ [ 6 ] ] })).to be_invalid
    end

    it "leaves room for sports that score differently" do
      expect(build_match(score_data: { "points" => 21 })).to be_valid
    end
  end

  describe "a score that agrees with the winner" do
    it "turns around sets typed from the winner's side when player2 won" do
      match = build_match(winner: bob, score_data: { "sets" => [ [ 6, 2 ], [ 6, 3 ] ] })

      expect(match).to be_valid
      expect(match.sets).to eq [ [ 2, 6 ], [ 3, 6 ] ]
    end

    it "leaves a score that already reads from player1's side" do
      match = build_match(winner: bob, score_data: { "sets" => [ [ 2, 6 ], [ 6, 4 ], [ 3, 6 ] ] })

      expect(match).to be_valid
      expect(match.sets).to eq [ [ 2, 6 ], [ 6, 4 ], [ 3, 6 ] ]
    end

    it "leaves an even count of sets as typed" do
      match = build_match(winner: bob, score_data: { "sets" => [ [ 6, 2 ], [ 3, 6 ] ] })

      expect(match).to be_valid
      expect(match.sets).to eq [ [ 6, 2 ], [ 3, 6 ] ]
    end

    it "rejects more than five sets and more than 99 games" do
      expect(build_match(score_data: { "sets" => Array.new(6) { [ 6, 0 ] } })).to be_invalid
      expect(build_match(score_data: { "sets" => [ [ 100, 0 ] ] })).to be_invalid
    end

    it "rejects a score too long to be one" do
      match = build_match(score_data: { "sets" => [ [ 6, 0 ] ], "note" => "x" * 2_000 })

      expect(match).to be_invalid
      expect(match.errors).to be_of_kind(:score_data, :score_too_large)
    end
  end

  describe "played_at" do
    it "cannot be in the future" do
      match = build_match(played_at: 2.days.from_now)

      expect(match).to be_invalid
      expect(match.errors).to be_of_kind(:played_at, :must_not_be_in_the_future)
    end

    it "cannot be before the challenge was sent" do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted, proposed_at: 2.days.ago)
      match = build_match(challenge: challenge, played_at: 10.days.ago)

      expect(match).to be_invalid
      expect(match.errors).to be_of_kind(:played_at, :before_the_challenge)
    end

    it "does not stop a result recorded before these rules from being confirmed" do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :played, proposed_at: 2.days.ago)
      match = build_match(challenge: challenge, played_at: 10.days.ago, reporter: alice)
      match.save!(validate: false)

      match.confirm_by!(bob)

      expect(match.reload).to be_status_confirmed
    end
  end

  describe "one match per challenge" do
    it "refuses a second match on the same challenge" do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted)
      create(:match, challenge: challenge, sport: sport, player1: alice, player2: bob, winner: alice, reporter: alice)

      duplicate = build_match(challenge: challenge)

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "still allows many matches with no challenge attached" do
      2.times { expect(build_match(challenge: nil).save).to be true }
    end
  end

  describe "#auto_confirm_at" do
    it "is 48 hours after the report" do
      reported = Time.utc(2026, 8, 30, 12, 0, 0)

      expect(build_match(reported_at: reported).auto_confirm_at).to eq(reported + 48.hours)
    end
  end

  describe "#loser and #opponent_of" do
    it "reads from whichever side you ask" do
      match = build_match(winner: bob)

      expect(match.loser).to eq alice
      expect(match.opponent_of(alice)).to eq bob
      expect(match.opponent_of(bob)).to eq alice
    end
  end

  describe ".involving" do
    it "finds matches on either side and ignores everyone else's" do
      mine = create(:match, sport: sport, player1: alice, player2: bob, winner: bob, reporter: bob)
      create(:match, sport: sport, player1: carol, player2: create(:user), winner: carol, reporter: carol)

      expect(described_class.involving(alice)).to contain_exactly(mine)
      expect(described_class.involving(bob)).to contain_exactly(mine)
    end
  end

  describe "rating_outcome" do
    it "starts out pending" do
      expect(create(:match).rating_outcome).to eq "pending"
    end
  end
end
