require "rails_helper"

RSpec.describe Rating, type: :model do
  let(:tennis) { Sport.find_by!(slug: "tennis") }

  it "has a valid factory" do
    expect(build(:rating)).to be_valid
  end

  it "allows one rating per user and sport" do
    user = create(:user)
    duplicate = Rating.new(user: user, sport: tennis)

    expect(duplicate).to be_invalid
  end

  describe "#display_score" do
    it "is the rating on the NTRP scale, two decimals: 1500 is 3.5, 300 points a step" do
      expect(build(:rating, mu: 1523.6).display_score).to eq 3.57
      expect(build(:rating, mu: 1500.0).display_score).to eq 3.5
      expect(build(:rating, mu: 1650.0).display_score).to eq 4.0
    end
  end

  describe "while the rating is still provisional" do
    it "counts as provisional until enough matches are played" do
      expect(build(:rating, matches_played: 0)).to be_provisional
      expect(build(:rating, matches_played: described_class::PROVISIONAL_AFTER - 1)).to be_provisional
      expect(build(:rating, matches_played: described_class::PROVISIONAL_AFTER)).not_to be_provisional
    end

    it "says how many matches are still needed" do
      expect(build(:rating, matches_played: 2).matches_to_calibrate).to eq 3
      expect(build(:rating, matches_played: 9).matches_to_calibrate).to eq 0
    end

    # A first win can move a new player by about 170 points. Publishing that as a
    # settled number is the rating lying about how much it knows.
    it "refuses to publish a score" do
      expect(build(:rating, mu: 1523.6, matches_played: 1).public_score).to be_nil
      expect(build(:rating, mu: 1523.6, matches_played: 5).public_score).to eq 3.57
    end
  end

  describe "#confidence" do
    it "reads straight off the rating deviation" do
      expect(build(:rating, rd: 350.0).confidence).to eq "low"
      expect(build(:rating, rd: 150.0).confidence).to eq "medium"
      expect(build(:rating, rd: 60.0).confidence).to eq "high"
    end
  end

  describe "#apply_self_declared_level!" do
    subject(:rating) { create(:user).rating_for(Sport.find_by!(slug: "tennis")) }

    it "starts the rating in the middle of the named NTRP band, as unsure as before" do
      rating.apply_self_declared_level!("4.0")

      expect(rating.mu).to eq Ntrp.starting_mu("4.0")
      expect(Ntrp.for_mu(rating.mu)).to eq "4.0"
      expect(rating.rd).to eq 350.0
      expect(rating).to be_provisional
    end

    it "records what the player said, read back as NTRP, whatever way it was written" do
      rating.apply_self_declared_level!("3,5")
      expect(rating.reload.self_declared_level).to eq "3.5"
      expect(rating.ntrp).to eq "3.5"
    end

    it "can be changed while nothing has been played yet" do
      rating.apply_self_declared_level!("2.5")
      rating.apply_self_declared_level!("4.5")

      expect(rating.mu).to eq Ntrp.starting_mu("4.5")
    end

    # Once results exist they decide, not an opinion.
    it "is refused once the rating is calibrated, which then shows its own NTRP" do
      rating.update!(matches_played: described_class::PROVISIONAL_AFTER, mu: 1650.0, self_declared_level: "2.5")

      expect(rating.apply_self_declared_level!("5.0")).to be false
      expect(rating.reload.mu).to eq 1650.0
      expect(rating.ntrp).to eq "4.0"
    end

    it "rejects a level that is not NTRP" do
      expect { rating.apply_self_declared_level!("legend") }.to raise_error(ArgumentError)
      expect { rating.apply_self_declared_level!("6.5") }.to raise_error(ArgumentError)
    end
  end

  describe "self-declared level" do
    it "is optional" do
      expect(build(:rating, self_declared_level: nil)).to be_valid
    end

    it "is only NTRP" do
      expect(build(:rating, self_declared_level: "beginner")).to be_invalid
      expect(build(:rating, self_declared_level: "3.0")).to be_valid
    end
  end

  describe "#current_rd" do
    it "is the stored deviation for a rating that has never moved" do
      expect(build(:rating, rd: 350.0, last_rated_at: nil).current_rd).to eq 350.0
    end

    it "grows while the player is away: a settled 60 is about 110 after a year" do
      rating = build(:rating, rd: 60.0, volatility: 0.06, last_rated_at: 365.days.ago)

      expect(rating.current_rd).to be_within(1).of(110)
    end

    it "never passes the deviation of a stranger" do
      rating = build(:rating, rd: 60.0, volatility: 0.06, last_rated_at: 30.years.ago)

      expect(rating.current_rd).to eq described_class::MAX_RD
    end

    it "lowers confidence for a rating nobody has tested in years" do
      rating = build(:rating, rd: 60.0, volatility: 0.06, last_rated_at: 3.years.ago)

      expect(rating.confidence).to eq "medium"
      rating.last_rated_at = 1.day.ago
      expect(rating.confidence).to eq "high"
    end
  end

  describe "reading a rating" do
    it "turns the deviation into a percentage: none for a stranger, all for a regular" do
      expect(build(:rating, rd: 350.0).reliability).to eq 0
      expect(build(:rating, rd: 50.0).reliability).to eq 100
      expect(build(:rating, rd: 200.0).reliability).to eq 50
    end

    it "gives the chance of winning from both ratings and both deviations" do
      a = build(:rating, mu: 1500.0, rd: 60.0)
      b = build(:rating, mu: 1600.0, rd: 60.0)

      expect(described_class.win_chance(a, a)).to eq 0.5
      expect(described_class.win_chance(a, b)).to be_within(0.01).of(0.36)
      expect(described_class.win_chance(a, b) + described_class.win_chance(b, a)).to be_within(1e-9).of(1)
    end

    it "reads a calibrated rating as the NTRP band it sits in" do
      expect(build(:rating, mu: 1499.0, matches_played: 10).ntrp).to eq "3.0"
      expect(build(:rating, mu: 1500.0, matches_played: 10).ntrp).to eq "3.5"
      expect(build(:rating, mu: 900.0, matches_played: 10).ntrp).to eq "2.0"
      expect(build(:rating, mu: 2600.0, matches_played: 10).ntrp).to eq "5.5"
      expect(build(:rating, mu: 1500.0, matches_played: 1).ntrp).to be_nil
    end
  end
end
