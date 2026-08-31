require "rails_helper"

RSpec.describe Court, type: :model do
  it "has a valid factory" do
    expect(build(:court)).to be_valid
  end

  it "needs a name and a city" do
    expect(build(:court, name: nil)).to be_invalid
    expect(build(:court, city: nil)).to be_invalid
  end

  it "allows the same name in another city" do
    create(:court, name: "Центральный", city: "Алматы")

    expect(build(:court, name: "Центральный", city: "Астана")).to be_valid
    expect(build(:court, name: "Центральный", city: "Алматы")).to be_invalid
  end

  describe "#label" do
    it "is what the challenge stores" do
      expect(build(:court, name: "Almaty Arena", district: "Медеуский").label)
        .to eq "Almaty Arena · Медеуский"
    end

    it "drops the district when there is none" do
      expect(build(:court, name: "Almaty Arena", district: nil).label).to eq "Almaty Arena"
    end
  end
end
