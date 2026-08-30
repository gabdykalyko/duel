require "rails_helper"

RSpec.describe PhoneNumber do
  describe ".normalize" do
    it "reads every way a Kazakh mobile gets written as the same number" do
      [
        "+7 (777) 123-45-67",
        "8 777 123 45 67",
        "87771234567",
        "77771234567",
        "+77771234567",
        "7771234567"
      ].each do |written|
        expect(described_class.normalize(written)).to eq("+77771234567"), "failed on #{written}"
      end
    end

    it "refuses anything that is not a Kazakh mobile" do
      [ "", nil, "123", "+1 415 555 0100", "+7 495 123 45 67", "abcdefghij" ].each do |bad|
        expect(described_class.normalize(bad)).to be_nil, "accepted #{bad.inspect}"
      end
    end
  end

  describe ".format" do
    it "reads back the way people write it" do
      expect(described_class.format("+77771234567")).to eq "+7 777 123 45 67"
    end
  end
end
