require "rails_helper"

RSpec.describe Notification, type: :model do
  it "has a valid factory" do
    expect(build(:notification)).to be_valid
  end

  describe ".create_safely" do
    it "creates the notification" do
      user = create(:user)

      expect { described_class.create_safely(user, :challenge_received, { "challenge_id" => 7 }) }
        .to change(described_class, :count).by(1)
    end

    # A failed notification must never take down the action that triggered it.
    it "swallows failures and returns nil" do
      user = create(:user)
      allow(user).to receive(:notifications).and_raise(ActiveRecord::StatementInvalid, "boom")

      expect(described_class.create_safely(user, :challenge_received)).to be_nil
    end
  end

  describe "scopes" do
    it "lists unread newest first" do
      user = create(:user)
      create(:notification, user: user, read_at: Time.current)
      old_unread = create(:notification, user: user, created_at: 1.day.ago)
      new_unread = create(:notification, user: user, created_at: 1.minute.ago)

      expect(user.notifications.unread.recent.to_a).to eq [ new_unread, old_unread ]
    end
  end
end
