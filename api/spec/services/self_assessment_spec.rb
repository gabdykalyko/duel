require "rails_helper"

RSpec.describe SelfAssessment do
  def level_for(versus_club_player:, tournaments:, serve:)
    described_class.new(
      "versus_club_player" => versus_club_player,
      "tournaments"        => tournaments,
      "serve"              => serve
    ).level
  end

  describe "the bands people actually land in" do
    it "puts someone who loses, has never entered a tournament and cannot serve at the bottom" do
      expect(level_for(versus_club_player: "usually_lose", tournaments: "never", serve: "not_yet"))
        .to eq "2.0"
    end

    # A working serve alone does not make you a club-level player.
    it "keeps a losing player near the bottom even with a reliable serve" do
      expect(level_for(versus_club_player: "usually_lose", tournaments: "never", serve: "reliable"))
        .to eq "2.5"
    end

    it "reads holding your own against a club player as the middle" do
      expect(level_for(versus_club_player: "even", tournaments: "never", serve: "half"))
        .to eq "3.0"
    end

    # Entering tournaments but losing to club players is still the middle.
    it "does not promote a tournament entrant who loses" do
      expect(level_for(versus_club_player: "usually_lose", tournaments: "regularly", serve: "reliable"))
        .to eq "3.0"
    end

    it "reads winning as 4.0" do
      expect(level_for(versus_club_player: "usually_win", tournaments: "never", serve: "reliable"))
        .to eq "4.0"
    end

    it "reserves the top band for winning regular tournament players" do
      expect(level_for(versus_club_player: "usually_win", tournaments: "regularly", serve: "reliable"))
        .to eq "5.0"
    end
  end

  it "never lands outside the NTRP scale" do
    described_class::VERSUS_CLUB_PLAYER.each_key do |a|
      described_class::TOURNAMENTS.each_key do |b|
        described_class::SERVE.each_key do |c|
          level = level_for(versus_club_player: a, tournaments: b, serve: c)
          expect(Ntrp::LEVELS).to include(level)
        end
      end
    end
  end

  it "refuses an answer it does not recognise" do
    expect { level_for(versus_club_player: "grand_slam", tournaments: "never", serve: "half") }
      .to raise_error(described_class::InvalidAnswer)
  end

  it "refuses a half-finished questionnaire" do
    expect { described_class.new("versus_club_player" => "even").level }
      .to raise_error(described_class::InvalidAnswer)
  end
end
