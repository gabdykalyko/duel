require "swagger_helper"

RSpec.describe "Push devices", type: :request do
  let(:user) { create(:user) }
  let(:Authorization) { auth_headers_for(user)["Authorization"] }

  path "/push_devices" do
    post "Register this phone for push (after sign-in, on every launch)" do
      tags "Push"
      operationId "registerPushDevice"
      security [ { bearer: [] } ]
      consumes "application/json"
      parameter name: :body, in: :body, schema: {
        type: :object,
        properties: {
          token: { type: :string, description: "Expo push token, ExponentPushToken[…]" },
          platform: { type: :string, enum: %w[ios android] },
          locale: { type: :string, enum: User::AVAILABLE_LOCALES }
        },
        required: %w[token platform]
      }
      response "204", "registered" do
        let(:body) { { token: "ExponentPushToken[abc]", platform: "ios", locale: "ru" } }
        run_test!
      end
    end

    delete "Stop pushing to this phone (before sign-out)" do
      tags "Push"
      operationId "unregisterPushDevice"
      security [ { bearer: [] } ]
      consumes "application/json"
      parameter name: :body, in: :body, schema: { type: :object, properties: { token: { type: :string } }, required: %w[token] }
      response "204", "forgotten" do
        let(:body) { { token: "ExponentPushToken[abc]" } }
        run_test!
      end
    end
  end
end
