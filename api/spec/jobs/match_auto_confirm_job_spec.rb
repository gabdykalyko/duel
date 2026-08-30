require "rails_helper"

RSpec.describe MatchAutoConfirmJob, type: :job do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let(:match) { create(:match, sport: sport, player1: alice, player2: bob, winner: alice, reporter: alice) }

  it "confirms a match nobody answered and stamps the time" do
    travel_to(match.auto_confirm_at + 1.second) do
      described_class.perform_now(match.id)

      expect(match.reload).to be_status_confirmed
      expect(match.confirmed_at).to eq Time.current
    end
  end

  it "queues the rating recalculation" do
    travel_to(match.auto_confirm_at + 1.second) do
      expect { described_class.perform_now(match.id) }
        .to have_enqueued_job(RatingRecalculationJob).with(match.id)
    end
  end

  # A correction restarts the 48h clock; the job left over from the round
  # before it must not confirm the corrected result early.
  it "refuses to fire before the clock it was scheduled for" do
    described_class.perform_now(match.id)

    expect(match.reload).to be_status_reported
  end

  it "leaves a disputed match alone" do
    match.update!(status: :disputed)

    described_class.perform_now(match.id)

    expect(match.reload).to be_status_disputed
  end

  it "leaves an already-confirmed match alone" do
    match.update!(status: :confirmed, confirmed_at: 1.day.ago)

    expect { described_class.perform_now(match.id) }.not_to have_enqueued_job(RatingRecalculationJob)
  end

  it "shrugs off a match that was deleted in the meantime" do
    expect { described_class.perform_now(match.id + 10_000) }.not_to raise_error
  end
end
