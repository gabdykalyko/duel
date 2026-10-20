require "rails_helper"

RSpec.describe Ntrp do
  it "puts 3.5 at 1500 and a half step every 150 points" do
    expect(described_class.floor("3.5")).to eq 1500.0
    expect(described_class.floor("4.0")).to eq 1650.0
    expect(described_class.floor("3.0")).to eq 1350.0
    expect(described_class.for_mu(1649.9)).to eq "3.5"
    expect(described_class.for_mu(1650.0)).to eq "4.0"
  end

  it "has no floor below 2.0 or ceiling above 5.5" do
    expect(described_class.for_mu(100)).to eq "2.0"
    expect(described_class.for_mu(3000)).to eq "5.5"
    expect(described_class.mu_range("2.0")).to cover(-1e9)
    expect(described_class.mu_range("5.5")).to cover(1e9)
  end

  it "starts a named level in the middle of its band" do
    Ntrp::LEVELS.each do |level|
      expect(described_class.for_mu(described_class.starting_mu(level))).to eq level
    end
  end

  it "reads the ways people write a level, and nothing else" do
    expect(described_class.normalize("3,5")).to eq "3.5"
    expect(described_class.normalize(3)).to eq "3.0"
    expect(described_class.normalize(35)).to eq "3.5"
    expect(described_class.normalize("3.25")).to be_nil
    expect(described_class.normalize("7.0")).to be_nil
    expect(described_class.normalize("intermediate")).to be_nil
  end

  it "shows a rating on the NTRP scale whose whole part is its band" do
    expect(described_class.scale(1586)).to eq 3.78
    expect(described_class.scale(1499)).to eq 3.49
    expect(described_class.scale_delta(12)).to eq 0.04
    expect(described_class.signed(-0.08)).to eq "−0.08"
    [ 1210, 1499, 1500, 1649, 1800, 2050 ].each do |mu|
      band = described_class.for_mu(mu)
      expect((described_class.scale(mu) * 2).floor / 2.0).to eq band.to_f
    end
  end
end
