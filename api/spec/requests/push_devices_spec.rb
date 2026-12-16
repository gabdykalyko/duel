require "rails_helper"

RSpec.describe "Push devices", type: :request do
  let(:user) { create(:user) }
  let(:token) { "ExponentPushToken[abc123]" }

  it "registers the phone for the player signed in on it, and moves it to whoever signs in next on it" do
    post "/push_devices", params: { token: token, platform: "ios", locale: "kk" }, headers: auth_headers_for(user), as: :json
    expect(response).to have_http_status(:ok)
    secret = json["device_secret"]
    expect(secret).to be_present
    expect(PushDevice.find_by!(token: token)).to have_attributes(user: user, platform: "ios", locale: "kk")

    # The same player again: nothing new to keep.
    post "/push_devices", params: { token: token, platform: "ios" }, headers: auth_headers_for(user), as: :json
    expect(json["device_secret"]).to be_nil

    other = create(:user)
    post "/push_devices", params: { token: token, platform: "ios", device_secret: secret }, headers: auth_headers_for(other), as: :json
    expect(response).to have_http_status(:ok)
    expect(PushDevice.where(token: token).sole.user).to eq other
  end

  it "does not hand another player's phone to somebody who only knows its token" do
    post "/push_devices", params: { token: token, platform: "ios" }, headers: auth_headers_for(user), as: :json
    thief = create(:user)

    post "/push_devices", params: { token: token, platform: "ios" }, headers: auth_headers_for(thief), as: :json
    expect(response).to have_http_status(:conflict)
    post "/push_devices", params: { token: token, platform: "ios", device_secret: "x" * 43 }, headers: auth_headers_for(thief), as: :json
    expect(response).to have_http_status(:conflict)

    expect(PushDevice.find_by!(token: token).user).to eq user
  end

  it "moves a phone registered before secrets once, and gives it one" do
    PushDevice.create!(user: user, token: token, platform: "android", last_seen_at: Time.current)
    other = create(:user)

    post "/push_devices", params: { token: token, platform: "android" }, headers: auth_headers_for(other), as: :json
    expect(response).to have_http_status(:ok)
    expect(json["device_secret"]).to be_present
    expect(PushDevice.find_by!(token: token).user).to eq other
  end

  it "refuses something that is not an Expo push token" do
    post "/push_devices", params: { token: "hello", platform: "ios" }, headers: auth_headers_for(user), as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "takes the phone back on sign-out, and only the player's own" do
    PushDevice.create!(user: user, token: token, platform: "android", last_seen_at: Time.current)
    stranger = create(:user)

    delete "/push_devices", params: { token: token }, headers: auth_headers_for(stranger), as: :json
    expect(PushDevice.exists?(token: token)).to be true

    delete "/push_devices", params: { token: token }, headers: auth_headers_for(user), as: :json
    expect(PushDevice.exists?(token: token)).to be false
  end

  it "forgets a suspended player's phones" do
    PushDevice.create!(user: user, token: token, platform: "android", last_seen_at: Time.current)
    user.suspend!("spam")
    expect(PushDevice.exists?(token: token)).to be false
  end

  it "is closed to anonymous callers" do
    post "/push_devices", params: { token: token, platform: "ios" }, as: :json
    expect(response).to have_http_status(:unauthorized)
  end
end
