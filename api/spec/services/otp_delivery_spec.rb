require "rails_helper"

RSpec.describe OtpDelivery do
  around do |example|
    previous = described_class.adapter
    example.run
    described_class.adapter = previous
  end

  # The suite-wide hook installs the capturing adapter; these examples are about
  # what happens when nothing has been installed at all, so it is cleared after
  # that hook has run rather than before it.
  before { described_class.instance_variable_set(:@adapter, nil) }

  def in_env(name)
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(name))
    yield
  end

  # config.x.anything answers with an empty OrderedOptions, and OrderedOptions
  # answers any method with nil — so an unconfigured adapter used to swallow
  # every code while the endpoint still reported success.
  it "falls back to the console when nothing is configured" do
    in_env("development") { expect(described_class.adapter).to eq described_class::Console }
  end

  it "refuses to pretend in production" do
    in_env("production") { expect { described_class.adapter }.to raise_error(described_class::NoProviderConfigured) }
  end

  it "uses a configured adapter that can actually deliver" do
    provider = described_class::Capturing.new
    allow(Rails.application.config.x).to receive(:otp_adapter).and_return(provider)

    described_class.deliver(phone: "+77771234567", code: "123456", channel: "whatsapp")

    expect(provider.sent.last).to include(phone: "+77771234567", code: "123456", channel: "whatsapp")
  end

  it "ignores a configured value that cannot deliver" do
    allow(Rails.application.config.x).to receive(:otp_adapter).and_return(ActiveSupport::OrderedOptions.new)

    in_env("development") { expect(described_class.adapter).to eq described_class::Console }
  end
end
