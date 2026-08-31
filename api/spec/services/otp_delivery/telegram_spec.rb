require "rails_helper"

RSpec.describe OtpDelivery::Telegram do
  # The seam the real adapter fills with Net::HTTP.
  def adapter(response, calls: [])
    described_class.new(token: "tok", http: lambda { |url, headers, body|
      calls << { url: url, headers: headers, body: body }
      response
    })
  end

  let(:ok) { { "ok" => true, "result" => { "request_id" => "req_1" } } }

  it "posts the number, our own code and the code's own lifetime" do
    calls = []
    adapter(ok, calls: calls).deliver(phone: "+77771234567", code: "123456", channel: "telegram")

    expect(calls.last[:body]).to include(phone_number: "+77771234567", code: "123456")
    expect(calls.last[:body][:ttl]).to eq PhoneVerification::EXPIRES_AFTER.to_i
  end

  it "authenticates with the gateway token" do
    calls = []
    adapter(ok, calls: calls).deliver(phone: "+77771234567", code: "123456", channel: "telegram")

    expect(calls.last[:headers]["Authorization"]).to eq "Bearer tok"
  end

  # The code is already issued, hashed and attempt-limited on our side; letting
  # Telegram generate one would split those limits across two systems.
  it "never asks the gateway to generate a code" do
    calls = []
    adapter(ok, calls: calls).deliver(phone: "+77771234567", code: "123456", channel: "telegram")

    expect(calls.last[:body]).not_to have_key(:code_length)
  end

  it "raises when the gateway refuses, so the job retries" do
    failing = adapter({ "ok" => false, "error" => "PHONE_INVALID" })

    expect { failing.deliver(phone: "+77771234567", code: "123456", channel: "telegram") }
      .to raise_error(described_class::DeliveryFailed, /PHONE_INVALID/)
  end

  it "raises on a response it cannot read" do
    expect { adapter("<html>").deliver(phone: "+77771234567", code: "1", channel: "telegram") }
      .to raise_error(described_class::DeliveryFailed)
  end

  # It reaches Telegram accounts and nothing else; offering SMS here would be
  # a promise the adapter cannot keep.
  it "refuses a channel it cannot speak" do
    expect { adapter(ok).deliver(phone: "+77771234567", code: "1", channel: "sms") }
      .to raise_error(OtpDelivery::UnsupportedChannel)
  end

  it "declares the one channel it serves" do
    expect(adapter(ok).channels).to eq [ "telegram" ]
  end
end
