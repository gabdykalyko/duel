require "rails_helper"

RSpec.describe TelegramLogin do
  let(:secret) { SecureRandom.alphanumeric(43) }
  let(:login) { described_class.start!(token: SecureRandom.alphanumeric(32), secret: secret) }

  it "keeps only a digest of the secret, and compares it in constant time" do
    expect(login.poll_secret_digest).not_to include(secret)
    expect(login.secret_matches?(secret)).to be true
    expect(login.secret_matches?("x" * 43)).to be false
    expect(login.secret_matches?(nil)).to be false
  end

  it "hands a confirmed sign-in out exactly once" do
    login.confirm_with!("id" => 42, "first_name" => "Дана")
    other_copy = described_class.find(login.id)

    expect(login.claim!).to be true
    expect(other_copy.claim!).to be false
    expect(login.reload).to be_status_used
  end

  it "cannot be confirmed once it has been answered or has run out" do
    expect(login.reject!).to eq :rejected
    expect(login.confirm_with!("id" => 42)).to eq :expired

    late = described_class.start!(token: SecureRandom.alphanumeric(32), secret: secret)
    travel_to(11.minutes.from_now) { expect(late.confirm_with!("id" => 42)).to eq :expired }
    expect(User.where(telegram_id: 42)).to be_empty
  end

  it "is swept a day after it expires" do
    login
    travel_to(1.day.from_now + 11.minutes) { expect { OverdueSweepJob.perform_now }.to change(described_class, :count).by(-1) }
  end

  it "does not hand out a confirmed sign-in after its ten minutes" do
    login = described_class.start!(token: SecureRandom.alphanumeric(32), secret: SecureRandom.alphanumeric(43))
    login.confirm_with!("id" => 800_100, "first_name" => "Дана")
    travel described_class::TTL + 1.second

    expect(login.claim!).to be(false)
  end
end
