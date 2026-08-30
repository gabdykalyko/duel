require "rails_helper"

RSpec.describe MatchDisputeExpiryJob, type: :job do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let(:challenge) { create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :played) }
  let(:match) do
    create(:match, challenge: challenge, sport: sport, player1: alice, player2: bob,
                   winner: alice, reporter: alice,
                   status: :disputed, disputed_at: Match::DISPUTE_VOID_AFTER.ago)
  end

  it "writes off a dispute nobody resolved" do
    described_class.perform_now(match.id)

    expect(match.reload).to be_status_voided
  end

  it "frees the challenge so the pair can report the game again" do
    described_class.perform_now(match.id)

    expect(challenge.reload).to be_status_accepted
    expect(match.reload.challenge_id).to be_nil
  end

  it "leaves both ratings untouched" do
    described_class.perform_now(match.id)

    expect(alice.rating_for(sport).reload.mu).to eq 1500.0
    expect(bob.rating_for(sport).reload.mu).to eq 1500.0
  end

  it "tells both players" do
    expect { described_class.perform_now(match.id) }
      .to change(Notification, :count).by(2)
    expect(Notification.last.kind).to eq "match_voided"
  end

  it "leaves a dispute that is not old enough alone" do
    match.update!(disputed_at: 1.hour.ago)

    described_class.perform_now(match.id)

    expect(match.reload).to be_status_disputed
  end

  it "leaves a match that was resolved in the meantime alone" do
    match.update!(status: :confirmed, confirmed_at: Time.current)

    described_class.perform_now(match.id)

    expect(match.reload).to be_status_confirmed
  end

  it "shrugs off a match that was deleted" do
    expect { described_class.perform_now(match.id + 10_000) }.not_to raise_error
  end
end
