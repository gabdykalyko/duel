require "rails_helper"

RSpec.describe ChallengeExpiryJob, type: :job do
  let(:challenge) { create(:challenge) }

  it "expires a challenge nobody ever answered" do
    described_class.perform_now(challenge.id)

    expect(challenge.reload).to be_status_expired
  end

  it "leaves an accepted challenge alone" do
    challenge.update!(status: :accepted)

    described_class.perform_now(challenge.id)

    expect(challenge.reload).to be_status_accepted
  end

  it "leaves a declined or cancelled challenge alone" do
    %i[declined cancelled played].each do |status|
      c = create(:challenge, status: status)
      described_class.perform_now(c.id)
      expect(c.reload.status).to eq status.to_s
    end
  end

  it "shrugs off a challenge that was deleted in the meantime" do
    expect { described_class.perform_now(challenge.id + 10_000) }.not_to raise_error
  end
end
