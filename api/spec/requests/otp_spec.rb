require "rails_helper"

RSpec.describe "Signing in with a one-time code", type: :request do
  let(:phone) { "+77771234567" }

  def request_code(number = phone, **params)
    post "/otp/request", params: { phone: number }.merge(params), as: :json
  end

  def verify(number = phone, code:)
    post "/otp/verify", params: { phone: number, code: code, accept_terms: true }, as: :json
  end

  def last_code = otp_mailbox.last_code_for(phone)

  describe "POST /otp/request" do
    it "sends a code" do
      request_code

      expect(response).to have_http_status(:ok)
      expect(otp_mailbox.sent.last).to include(phone: phone, channel: "sms")
    end

    it "reads a number however it was written" do
      request_code("8 777 123 45 67")

      expect(otp_mailbox.sent.last[:phone]).to eq phone
    end

    # Kazakhstan does not run on SMS alone, and the cheaper channels matter.
    it "delivers over whichever channel was asked for" do
      request_code(channel: "whatsapp")

      expect(otp_mailbox.sent.last[:channel]).to eq "whatsapp"
    end

    it "refuses a channel it does not know rather than choosing one silently" do
      request_code(channel: "carrier pigeon")

      expect(response).to have_http_status(:unprocessable_content)
      expect(otp_mailbox.sent).to be_empty
    end

    it "chooses one only when none was asked for" do
      request_code

      expect(response).to have_http_status(:ok)
      expect(otp_mailbox.sent.last[:channel]).to eq "sms"
    end

    # The gateway reaches only numbers that hold an account on it, so this is
    # the ordinary case for somebody signing up, not an exotic one.
    context "when the provider will not deliver" do
      # Refuses every send, the way the Telegram gateway refuses a number with
      # no Telegram account.
      let(:refusing) do
        Class.new do
          def deliver(**)
            raise OtpDelivery::Telegram::DeliveryFailed, "PHONE_NUMBER_INVALID"
          end
          def channels = [ "telegram" ]
        end.new
      end

      before { OtpDelivery.adapter = refusing }

      it "says so instead of reporting a code that went nowhere" do
        request_code

        expect(response).to have_http_status(:bad_gateway)
        expect(json["error"]).to include("Telegram")
        expect(json["channels"]).to eq [ "telegram" ]
      end

      it "leaves no code behind for a message nobody received" do
        expect { request_code }.not_to change(PhoneVerification, :count)
      end

      # Without this, five refused sends locked a number out for an hour and
      # then answered "too many codes" to somebody who never got one.
      it "does not spend the number's hourly allowance" do
        PhoneVerification::MAX_PER_PHONE.times { request_code }

        expect(response).to have_http_status(:bad_gateway)
      end

      it "answers the same way when the provider times out" do
        OtpDelivery.adapter = Class.new do
          def deliver(**) = raise(Timeout::Error, "took too long")
          def channels = [ "telegram" ]
        end.new

        request_code

        expect(response).to have_http_status(:bad_gateway)
        expect(PhoneVerification.count).to eq 0
      end

      it "answers in the caller's language" do
        post "/otp/request", params: { phone: phone, locale: "en" }, as: :json

        expect(json["error"]).to include("could not send")
      end
    end

    it "refuses anything that is not a Kazakh mobile" do
      request_code("+1 415 555 0100")

      expect(response).to have_http_status(:unprocessable_content)
      expect(otp_mailbox.sent).to be_empty
    end

    it "never puts the code in the database" do
      request_code

      expect(PhoneVerification.last.code_digest).not_to include(last_code)
    end

    # Each send is a paid message; the ceiling is in the database so a cold
    # cache cannot turn the endpoint into an open tap.
    it "stops after the per-number ceiling" do
      PhoneVerification::MAX_PER_PHONE.times do
        request_code
        travel 6.minutes
      end

      request_code

      expect(response).to have_http_status(:too_many_requests)
      expect(otp_mailbox.sent.size).to eq PhoneVerification::MAX_PER_PHONE
    end

    # Twilio's advice against SMS pumping: each further code to one number
    # waits a little longer, and the answer says how long.
    it "makes each further code wait longer, and says how long" do
      request_code
      request_code

      expect(response).to have_http_status(:too_many_requests)
      expect(json["retry_after"]).to be_between(1, 30)
      expect(response.headers["Retry-After"]).to eq json["retry_after"].to_s
      expect(json["error"]).to match(/через \d+ с/)

      travel 31.seconds
      request_code
      expect(response).to have_http_status(:ok)

      travel 31.seconds
      request_code
      expect(json["retry_after"]).to be_between(25, 30) # now a minute between codes
    end

    it "pauses sending for everyone past the daily ceiling, which is a fuse on the bill" do
      allow(PhoneVerification).to receive(:daily_cap).and_return(2)
      %w[+77010000101 +77010000102].each { |p| post "/otp/request", params: { phone: p }, as: :json }

      post "/otp/request", params: { phone: "+77010000103" }, as: :json

      expect(response).to have_http_status(:service_unavailable)
      expect(json["error"]).to include("приостановлена")
      expect(otp_mailbox.sent.size).to eq 2
    end
  end

  describe "GET /otp/channels" do
    it "says what this deployment can send over, without an account" do
      get "/otp/channels", as: :json

      expect(response).to have_http_status(:ok)
      expect(json["channels"]).to match_array(PhoneVerification.channels.keys)
    end

    # An adapter that speaks one channel must not let somebody pick another and
    # wonder where the code went.
    it "narrows to what the configured adapter can actually do" do
      allow(OtpDelivery).to receive(:available_channels).and_return([ "telegram" ])

      get "/otp/channels", as: :json

      expect(json["channels"]).to eq [ "telegram" ]
    end
  end

  describe "when only one channel is configured" do
    before { allow(OtpDelivery).to receive(:available_channels).and_return([ "telegram" ]) }

    it "refuses a channel this deployment cannot send over" do
      request_code(channel: "sms")

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["channels"]).to eq [ "telegram" ]
      expect(otp_mailbox.sent).to be_empty
    end

    it "falls back to the one that works when none was asked for" do
      request_code

      expect(response).to have_http_status(:ok)
      expect(json["channel"]).to eq "telegram"
    end
  end

  describe "POST /otp/verify" do
    before { request_code }

    it "creates the account on first use and says it is new" do
      expect { verify(code: last_code) }.to change(User, :count).by(1)

      expect(response).to have_http_status(:created)
      expect(json["new_user"]).to be true
      expect(json["user"]["phone"]).to eq phone
    end

    it "hands back a token that works" do
      verify(code: last_code)
      token = response.headers["Authorization"]

      get "/me", headers: { "Authorization" => token }, as: :json

      expect(response).to have_http_status(:ok)
      expect(json["user"]["phone"]).to eq phone
    end

    it "signs an existing player in rather than making a second account" do
      existing = create(:user, phone: phone)

      expect { verify(code: last_code) }.not_to change(User, :count)
      expect(json["user"]["id"]).to eq existing.id
      expect(json["new_user"]).to be false
    end

    it "records that the number is now proven" do
      verify(code: last_code)

      expect(User.find_by(phone: phone).phone_verified_at).to be_present
    end

    it "refuses a wrong code" do
      verify(code: "000000")

      expect(response).to have_http_status(:unauthorized)
      expect(User.count).to eq 0
    end

    it "refuses a code that has expired" do
      travel_to(PhoneVerification::EXPIRES_AFTER.from_now + 1.second) do
        verify(code: last_code)
      end

      expect(response).to have_http_status(:unauthorized)
    end

    it "will not let the same code in twice" do
      code = last_code
      verify(code: code)

      verify(code: code)

      expect(response).to have_http_status(:unauthorized)
    end

    it "stops guessing after a handful of tries" do
      PhoneVerification::MAX_ATTEMPTS.times { verify(code: "000000") }

      verify(code: last_code)

      expect(response).to have_http_status(:unauthorized)
    end
  end

  # rack-attack sits in front of the database ceiling and stops one source
  # hammering the app at all, including cycling through fresh codes.
  describe "throttling" do
    it "cuts off a source guessing codes" do
      request_code
      25.times { verify(code: "000000") }

      expect(response).to have_http_status(:too_many_requests)
    end

    it "cuts off a source asking for codes for many different numbers" do
      11.times { |i| request_code(format("+7777000%04d", i)) }

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "DELETE /logout" do
    it "revokes the token it was called with" do
      user = create(:user)
      headers = auth_headers_for(user)

      delete "/logout", headers: headers, as: :json
      expect(response).to have_http_status(:ok)

      get "/me", headers: headers, as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "keeps every door shut without a token" do
    get "/me", as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
