require "rails_helper"

RSpec.describe OpenGame, type: :model do
  let(:author) { create(:user) }

  it "refuses a time that has passed" do
    game = build(:open_game, user: author, starts_at: 1.hour.ago)
    expect(game).not_to be_valid
    expect(game.errors[:starts_at].join).not_to include("Translation missing")
  end

  it "refuses a time beyond the horizon" do
    game = build(:open_game, user: author, starts_at: (OpenGame::HORIZON + 1.day).from_now)
    expect(game).not_to be_valid
    expect(game.errors[:starts_at].join).not_to include("Translation missing")
  end

  it "takes the place and the city from a listed court" do
    court = create(:court, name: "Almaty Arena", district: "Бостандыкский", city: "Алматы")
    game = create(:open_game, user: author, court: court, location: nil, city: nil)
    expect(game.location).to eq "Almaty Arena · Бостандыкский"
    expect(game.city).to eq "Алматы"
  end

  it "caps how many postings one player keeps up" do
    create_list(:open_game, OpenGame::MAX_LISTED_PER_USER, user: author)
    game = build(:open_game, user: author)
    expect(game).not_to be_valid
    expect(game.errors.full_messages.join).not_to include("Translation missing")
  end

  it "does not count postings that are past or withdrawn against the cap" do
    create(:open_game, user: author, status: :withdrawn)
    past = create(:open_game, user: author)
    past.update_columns(starts_at: 1.hour.ago)
    create_list(:open_game, OpenGame::MAX_LISTED_PER_USER - 1, user: author)

    expect(build(:open_game, user: author)).to be_valid
  end

  describe "#state" do
    it "reads past once the time has gone, without anything running" do
      game = create(:open_game, user: author)
      expect(game.state).to eq "open"
      travel_to(game.starts_at + 1.minute) { expect(game.state).to eq "past" }
    end
  end

  describe "#fill_with!" do
    let(:game) { create(:open_game, user: author) }
    let!(:first)  { create(:challenge, opponent: author, open_game: game, scheduled_for: game.starts_at) }
    let!(:second) { create(:challenge, opponent: author, open_game: game, scheduled_for: game.starts_at) }

    it "fills the posting and declines the other responses" do
      declined = game.fill_with!(first)

      expect(game.reload).to be_status_filled
      expect(declined).to eq [ second ]
      expect(second.reload).to be_status_declined
    end

    it "refuses a posting that is no longer open" do
      game.update!(status: :withdrawn)
      expect(game.fill_with!(first)).to be_nil
    end
  end

  describe "#reopen!" do
    it "puts a filled posting back while its time is ahead" do
      game = create(:open_game, user: author, status: :filled)
      game.reopen!
      expect(game.reload).to be_status_open
    end

    it "leaves a past one alone" do
      game = create(:open_game, user: author, status: :filled)
      game.update_columns(starts_at: 1.hour.ago)
      game.reopen!
      expect(game.reload).to be_status_filled
    end
  end
end
