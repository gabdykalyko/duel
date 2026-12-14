require "rails_helper"

RSpec.describe OverdueSweepJob, type: :job do
  let(:sport) { Sport.find_by!(slug: "tennis") }

  # Everything here is the case where the scheduled job was lost: the deadline
  # has passed and nothing happened.
  describe "a match nobody confirmed" do
    it "confirms one whose 48 hours ran out" do
      match = create(:match, sport: sport, reported_at: 3.days.ago)

      perform_enqueued_jobs { described_class.perform_now }

      expect(match.reload).to be_status_confirmed
    end

    it "leaves one whose clock is still running" do
      match = create(:match, sport: sport, reported_at: 1.hour.ago)

      perform_enqueued_jobs { described_class.perform_now }

      expect(match.reload).to be_status_reported
    end

    it "leaves one that was already confirmed" do
      match = create(:match, :confirmed, sport: sport, reported_at: 3.days.ago)

      expect { perform_enqueued_jobs { described_class.perform_now } }
        .not_to change { match.reload.status }
    end
  end

  describe "a challenge nobody answered" do
    it "expires one past the time it was proposed for" do
      challenge = create(:challenge, sport: sport, scheduled_for: 2.days.from_now)
      challenge.update_column(:scheduled_for, 1.hour.ago)

      perform_enqueued_jobs { described_class.perform_now }

      expect(challenge.reload).to be_status_expired
    end

    it "expires one that has simply gone stale" do
      challenge = create(:challenge, sport: sport, scheduled_for: nil)
      challenge.update_column(:proposed_at, (Challenge::EXPIRE_AFTER + 1.day).ago)

      perform_enqueued_jobs { described_class.perform_now }

      expect(challenge.reload).to be_status_expired
    end

    it "leaves one that is still open" do
      challenge = create(:challenge, sport: sport, scheduled_for: 3.days.from_now)

      perform_enqueued_jobs { described_class.perform_now }

      expect(challenge.reload).to be_status_pending
    end

    it "leaves one that was answered" do
      challenge = create(:challenge, sport: sport, status: :accepted, scheduled_for: nil)
      challenge.update_column(:proposed_at, (Challenge::EXPIRE_AFTER + 1.day).ago)

      expect { perform_enqueued_jobs { described_class.perform_now } }
        .not_to change { challenge.reload.status }
    end
  end

  describe "a dispute nobody settled" do
    it "voids one that stood for a week" do
      match = create(:match, sport: sport, status: :disputed, disputed_at: 8.days.ago)

      perform_enqueued_jobs { described_class.perform_now }

      expect(match.reload).to be_status_voided
    end

    it "leaves one still inside its week" do
      match = create(:match, sport: sport, status: :disputed, disputed_at: 1.day.ago)

      perform_enqueued_jobs { described_class.perform_now }

      expect(match.reload).to be_status_disputed
    end
  end

  it "does nothing at all when nothing is overdue" do
    create(:match, sport: sport, reported_at: 1.hour.ago)

    expect(described_class.perform_now).to eq(
      matches_to_confirm: 0, challenges_to_expire: 0, disputes_to_void: 0, reminders: 0, seasons_to_close: 0, arenas_to_close: 0,
      telegram_logins_deleted: 0
    )
  end

  # The jobs it hands to all re-check their own deadline under a row lock, so
  # two sweeps racing are the same as one.
  it "is safe to run twice" do
    match = create(:match, sport: sport, reported_at: 3.days.ago)

    perform_enqueued_jobs { described_class.perform_now }
    expect { perform_enqueued_jobs { described_class.perform_now } }
      .not_to change { match.reload.confirmed_at }
  end
end
