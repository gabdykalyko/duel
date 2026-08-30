require "rails_helper"

RSpec.describe AdminCredentials do
  def in_env(name)
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(name))
    yield
  end

  around do |example|
    original = ENV.to_hash.slice("AVO_USERNAME", "AVO_PASSWORD")
    ENV.delete("AVO_USERNAME")
    ENV.delete("AVO_PASSWORD")
    example.run
    ENV["AVO_USERNAME"] = original["AVO_USERNAME"]
    ENV["AVO_PASSWORD"] = original["AVO_PASSWORD"]
  end

  it "falls back to admin/admin in development" do
    in_env("development") do
      expect(described_class).to be_configured
      expect(described_class.username).to eq "admin"
      expect(described_class.password).to eq "admin"
    end
  end

  # The whole point: a deploy that forgets the variables must lock Avo, not
  # publish every record behind a password everyone knows.
  it "is unconfigured in production when the variables are unset" do
    in_env("production") { expect(described_class).not_to be_configured }
  end

  it "treats a blank variable as unset" do
    ENV["AVO_USERNAME"] = ""
    ENV["AVO_PASSWORD"] = "s3cret"

    in_env("production") { expect(described_class).not_to be_configured }
  end

  it "uses the variables when they are set, in any environment" do
    ENV["AVO_USERNAME"] = "duel-admin"
    ENV["AVO_PASSWORD"] = "s3cret"

    in_env("production") do
      expect(described_class).to be_configured
      expect(described_class.username).to eq "duel-admin"
    end
  end

  it "prefers the variables over the development default" do
    ENV["AVO_USERNAME"] = "duel-admin"
    ENV["AVO_PASSWORD"] = "s3cret"

    in_env("development") { expect(described_class.username).to eq "duel-admin" }
  end
end
