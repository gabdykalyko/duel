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
    it "rounds mu to the familiar 1500 scale" do
      expect(build(:rating, mu: 1523.6).display_score).to eq 1524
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

    # A first win can move a new player by over 200 points. Publishing that as a
    # settled number is the rating lying about how much it knows.
    it "refuses to publish a score" do
      expect(build(:rating, mu: 1523.6, matches_played: 1).public_score).to be_nil
      expect(build(:rating, mu: 1523.6, matches_played: 5).public_score).to eq 1524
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

    it "moves the starting point without pretending to know more" do
      rating.apply_self_declared_level!("advanced")

      expect(rating.mu).to eq described_class::STARTING_MU.fetch("advanced")
      expect(rating.rd).to eq 350.0
      expect(rating).to be_provisional
    end

    it "records what the player said about themselves" do
      rating.apply_self_declared_level!(:beginner)

      expect(rating).to be_level_beginner
    end

    it "can be changed while nothing has been played yet" do
      rating.apply_self_declared_level!("beginner")
      rating.apply_self_declared_level!("pro")

      expect(rating.mu).to eq described_class::STARTING_MU.fetch("pro")
    end

    # Once results exist they decide, not an opinion.
    it "is refused once the rating is calibrated" do
      rating.update!(matches_played: described_class::PROVISIONAL_AFTER, mu: 1650.0)

      expect(rating.apply_self_declared_level!("pro")).to be false
      expect(rating.reload.mu).to eq 1650.0
    end

    it "rejects a level that does not exist" do
      expect { rating.apply_self_declared_level!("legend") }.to raise_error(ArgumentError)
    end
  end

  describe "self-declared level" do
    it "is optional" do
      expect(build(:rating, self_declared_level: nil)).to be_valid
    end

    it "reads with a level_ prefix" do
      expect(build(:rating, self_declared_level: :intermediate)).to be_level_intermediate
    end
  end
end
