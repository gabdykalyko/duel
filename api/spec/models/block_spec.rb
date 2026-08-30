require "rails_helper"

RSpec.describe Block, type: :model do
  it "has a valid factory" do
    expect(build(:block)).to be_valid
  end

  it "keeps one row per direction" do
    block = create(:block)
    duplicate = build(:block, blocker: block.blocker, blocked: block.blocked)

    expect(duplicate).to be_invalid
    expect(duplicate.errors[:blocker_id]).to be_present
  end

  it "allows the mirror block" do
    block = create(:block)

    expect(build(:block, blocker: block.blocked, blocked: block.blocker).save).to be true
  end

  it "refuses blocking yourself" do
    user = create(:user)
    block = build(:block, blocker: user, blocked: user)

    expect(block).to be_invalid
    expect(block.errors).to be_of_kind(:blocked, :must_differ_from_blocker)
    expect(block.errors.full_messages.join).not_to include("Translation missing")
  end
end
