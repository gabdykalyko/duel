require "rails_helper"

RSpec.describe Sport, type: :model do
  it "has a valid factory" do
    expect(build(:sport)).to be_valid
  end

  it "keeps slugs unique" do
    create(:sport, slug: "padel")

    expect(build(:sport, slug: "padel")).to be_invalid
  end

  it "requires translations" do
    expect(build(:sport, name_translations: {})).to be_invalid
  end

  it "ships tennis translated into all three languages" do
    expect(Sport.find_by!(slug: "tennis").name_translations.keys).to include("ru", "kk", "en")
  end

  describe "#name" do
    subject(:sport) { build(:sport, slug: "table-tennis", name_translations: { "ru" => "Теннис", "en" => "Tennis" }) }

    it "answers in the asked-for language" do
      expect(sport.name(:ru)).to eq "Теннис"
    end

    it "falls back to English when a language is missing" do
      expect(sport.name(:kk)).to eq "Tennis"
    end

    it "falls back to the slug when nothing is translated" do
      expect(build(:sport, slug: "table-tennis", name_translations: { "de" => "x" }).name(:kk)).to eq "Table Tennis"
    end
  end

  it "refuses to disappear while players are rated in it" do
    user = create(:user)
    sport = user.sports.first

    expect(sport.destroy).to be false
  end
end
