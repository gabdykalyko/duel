require "rails_helper"

# The initializer itself is loaded, so what is tested is the configuration that
# runs in production.
RSpec.describe "config/initializers/sentry.rb" do # rubocop:disable RSpec/DescribeClass
  let(:dsn) { "https://public@example.invalid/1" }

  def load_initializer(env = {})
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:fetch).and_call_original
    env.each do |key, value|
      allow(ENV).to receive(:[]).with(key).and_return(value)
      allow(ENV).to receive(:fetch).with(key).and_return(value)
    end
    load Rails.root.join("config/initializers/sentry.rb")
  end

  after { Sentry.close if Sentry.initialized? }

  it "does nothing without a DSN" do
    load_initializer("SENTRY_DSN" => nil)

    expect(Sentry.initialized?).to be false
  end

  context "with a DSN" do
    before { load_initializer("SENTRY_DSN" => dsn, "SOURCE_COMMIT" => "abc1234", "SENTRY_RELEASE" => nil) }

    it "sends no personal data by default and names the build" do
      expect(Sentry.initialized?).to be true
      expect(Sentry.configuration.send_default_pii).to be false
      expect(Sentry.configuration.release).to eq "abc1234"
    end

    it "filters the socket token and the player's position out of the query string" do
      env = Rack::MockRequest.env_for("https://duel.hokage.dev/cable?token=secret.jwt.here&near=43.2,76.9&sport=tennis")
      event = Sentry.get_current_client.event_from_message("boom")
      event.send(:add_request_interface, env) # what sentry-rails does for a request

      scrubbed = Sentry.configuration.before_send.call(event, nil)

      expect(scrubbed.request.to_h.to_json).not_to include("secret.jwt.here", "43.2")
    end

    it "filters a query string Sentry did keep, the same way as the logs" do
      event = Sentry.get_current_client.event_from_message("boom")
      event.send(:add_request_interface, Rack::MockRequest.env_for("https://duel.hokage.dev/players"))
      event.request.query_string = "token=secret.jwt.here&near=43.2,76.9&sport=tennis"

      query = Sentry.configuration.before_send.call(event, nil).request.query_string

      expect(Rack::Utils.parse_nested_query(query)).to eq("token" => "[FILTERED]", "near" => "[FILTERED]", "sport" => "tennis")
    end

    it "drops a failed job's arguments" do
      event = Sentry.get_current_client.event_from_message("TelegramPhotoJob failed")
      event.extra = { active_job: "TelegramPhotoJob", arguments: [ 12, "file-id" ] }

      scrubbed = Sentry.configuration.before_send.call(event, nil)

      expect(scrubbed.extra[:arguments]).to eq "[filtered]"
    end
  end
end
