require "rails_helper"

RSpec.describe Challenge, type: :model do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  it "has a valid factory" do
    expect(build(:challenge)).to be_valid
  end

  it "requires a proposed time" do
    expect(build(:challenge, proposed_at: nil)).to be_invalid
  end

  it "refuses a challenge to yourself" do
    challenge = build(:challenge, challenger: alice, opponent: alice)

    expect(challenge).to be_invalid
    expect(challenge.errors).to be_of_kind(:opponent, :must_differ_from_challenger)
  end

  describe "the state machine" do
    subject(:challenge) { create(:challenge, challenger: alice, opponent: bob, sport: sport) }

    it "starts pending" do
      expect(challenge).to be_status_pending
    end

    it "walks pending -> accepted -> played" do
      challenge.update!(status: :accepted)
      expect(challenge).to be_status_accepted

      challenge.update!(status: :played)
      expect(challenge).to be_status_played
    end

    it "knows every state the product uses" do
      expect(described_class.statuses.keys)
        .to match_array(%w[pending accepted declined cancelled played expired])
    end
  end

  describe "#opponent_for" do
    it "returns the other side whichever end you hold" do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport)

      expect(challenge.opponent_for(alice)).to eq bob
      expect(challenge.opponent_for(bob)).to eq alice
    end
  end

  describe ".involving" do
    it "covers challenges sent and received, and nothing else" do
      sent     = create(:challenge, challenger: alice, opponent: bob, sport: sport)
      received = create(:challenge, challenger: bob, opponent: alice, sport: sport)
      other    = create(:challenge, sport: sport)

      expect(described_class.involving(alice)).to contain_exactly(sent, received)
      expect(described_class.involving(alice)).not_to include(other)
    end
  end

  describe "#match" do
    it "is nullified rather than destroyed when the challenge goes away" do
      challenge = create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted)
      match = create(:match, challenge: challenge, sport: sport, player1: alice, player2: bob,
                             winner: alice, reporter: alice)

      challenge.destroy!

      expect(match.reload.challenge_id).to be_nil
    end
  end
end
