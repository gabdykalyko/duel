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

  describe "self-declared level" do
    it "is optional" do
      expect(build(:rating, self_declared_level: nil)).to be_valid
    end

    it "reads with a level_ prefix" do
      expect(build(:rating, self_declared_level: :intermediate)).to be_level_intermediate
    end
  end
end
