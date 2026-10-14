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

  describe ".matching" do
    let!(:arena) { create(:court, name: "Almaty Arena", district: "Медеуский") }

    it "finds a court by the label the form offers, its name, or its name and more" do
      expect(Court.matching("Almaty Arena · Медеуский")).to eq arena
      expect(Court.matching("  almaty arena ")).to eq arena
      expect(Court.matching("Almaty Arena, корт 3")).to eq arena
    end

    it "finds nothing in text that only begins like a court's name, or in a closed court" do
      expect(Court.matching("Almaty Arenas")).to be_nil
      expect(Court.matching("у Арены")).to be_nil
      arena.update!(active: false)
      expect(Court.matching("Almaty Arena")).to be_nil
    end

    it "takes the longer name and, between namesakes, the one in the player's city" do
      park = create(:court, name: "Almaty Arena Park")
      astana = create(:court, name: "Центральный", city: "Астана")
      almaty = create(:court, name: "Центральный", city: "Алматы")

      expect(Court.matching("Almaty Arena Park, 2")).to eq park
      expect(Court.matching("Центральный", city: "Астана")).to eq astana
      expect(Court.matching("Центральный", city: "Алматы")).to eq almaty
    end
  end
end
