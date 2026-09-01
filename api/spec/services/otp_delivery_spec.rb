require "rails_helper"

RSpec.describe OtpDelivery do
  around do |example|
    previous = described_class.adapter
    # These examples are about how the adapter is resolved, so they must not
    # inherit a token that dotenv read out of a developer's .env.
    token = ENV.delete("TELEGRAM_GATEWAY_TOKEN")
    example.run
    ENV["TELEGRAM_GATEWAY_TOKEN"] = token if token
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

  it "builds a Telegram adapter from the environment when one is configured" do
    ENV["TELEGRAM_GATEWAY_TOKEN"] = "tok"
    allow(Rails.application.config.x).to receive(:otp_adapter).and_return(ActiveSupport::OrderedOptions.new)

    in_env("production") { expect(described_class.adapter).to be_a(described_class::Telegram) }
  end

  describe ".available_channels" do
    it "offers all of them when the console is standing in" do
      in_env("development") { expect(described_class.available_channels).to match_array(PhoneVerification.channels.keys) }
    end

    it "offers only what the configured adapter can actually send" do
      allow(Rails.application.config.x).to receive(:otp_adapter)
        .and_return(described_class::Telegram.new(token: "tok"))

      expect(described_class.available_channels).to eq [ "telegram" ]
    end
  end

  # Everything upstream has the same job to do whichever way a send failed:
  # tell the person, and give them back the attempt.
  describe ".deliver when the provider will not" do
    def with_adapter(&block)
      described_class.adapter = Class.new(&block).new
    end

    it "passes a provider's own refusal through" do
      with_adapter { def deliver(**) = raise(OtpDelivery::Telegram::DeliveryFailed, "PHONE_NUMBER_INVALID") }

      expect { described_class.deliver(phone: "+77771234567", code: "1", channel: "telegram") }
        .to raise_error(described_class::DeliveryFailed, /PHONE_NUMBER_INVALID/)
    end

    it "turns a network failure into the same thing" do
      with_adapter { def deliver(**) = raise(Errno::ECONNREFUSED) }

      expect { described_class.deliver(phone: "+77771234567", code: "1", channel: "telegram") }
        .to raise_error(described_class::DeliveryFailed, /ECONNREFUSED/)
    end

    it "does not swallow a channel nobody can send over" do
      with_adapter { def deliver(**) = raise(OtpDelivery::UnsupportedChannel, "no") }

      expect { described_class.deliver(phone: "+77771234567", code: "1", channel: "sms") }
        .to raise_error(described_class::UnsupportedChannel)
    end
  end

  it "ignores a configured value that cannot deliver" do
    allow(Rails.application.config.x).to receive(:otp_adapter).and_return(ActiveSupport::OrderedOptions.new)

    in_env("development") { expect(described_class.adapter).to eq described_class::Console }
  end
end
