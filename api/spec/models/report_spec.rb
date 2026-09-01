require "rails_helper"

RSpec.describe Report, type: :model do
  it "has a valid factory" do
    expect(build(:report)).to be_valid
  end

  it "refuses reporting yourself" do
    user = create(:user)
    report = build(:report, reporter: user, reported: user)

    expect(report).to be_invalid
    expect(report.errors).to be_of_kind(:reported, :must_differ_from_reporter)
    expect(report.errors.full_messages.join).not_to include("Translation missing")
  end

  it "wants details when the reason is 'other'" do
    report = build(:report, reason: :other, details: nil)

    expect(report).to be_invalid
    expect(report.errors[:details]).to be_present
  end

  it "keeps one open report per pair" do
    first = create(:report)
    second = build(:report, reporter: first.reporter, reported: first.reported)

    expect(second).to be_invalid
    expect(second.errors.full_messages.join).not_to include("Translation missing")
  end

  it "lets the same pair report again once the first is settled" do
    first = create(:report)
    first.update!(status: :dismissed)

    expect(build(:report, reporter: first.reporter, reported: first.reported)).to be_valid
  end

  it "lets the other person report back" do
    first = create(:report)

    expect(build(:report, reporter: first.reported, reported: first.reporter)).to be_valid
  end

  it "caps how many people one player can report in a day" do
    reporter = create(:user)
    Report::DAILY_LIMIT.times { create(:report, reporter: reporter) }

    over = build(:report, reporter: reporter)
    expect(over).to be_invalid
    expect(over.errors.full_messages.join).not_to include("Translation missing")
  end

  it "counts only the last day towards that cap" do
    reporter = create(:user)
    Report::DAILY_LIMIT.times do
      create(:report, reporter: reporter).update_column(:created_at, 2.days.ago)
    end

    expect(build(:report, reporter: reporter)).to be_valid
  end

  it "stamps reviewed_at when the operator settles it" do
    report = create(:report)

    expect { report.update!(status: :reviewed) }
      .to change { report.reload.reviewed_at }.from(nil)
  end
end
