require "rails_helper"

RSpec.describe "Universal links", type: :request do
  it "answers 404 until the store accounts exist" do
    get "/.well-known/apple-app-site-association"
    expect(response).to have_http_status(:not_found)
    get "/.well-known/assetlinks.json"
    expect(response).to have_http_status(:not_found)
  end

  it "claims the app's screens and a player's card for the iOS app" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APPLE_TEAM_ID").and_return("ABCDE12345")

    get "/.well-known/apple-app-site-association"

    detail = JSON.parse(response.body).dig("applinks", "details", 0)
    expect(detail["appIDs"]).to eq [ "ABCDE12345.kz.duel.app" ]
    expect(detail["components"].map { |c| c["/"] }).to eq %w[/app/* /i/* /kk/i/*]
  end

  it "names the Android app and its signing certificates" do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ANDROID_CERT_SHA256", "").and_return("AA:BB, CC:DD")

    get "/.well-known/assetlinks.json"

    target = JSON.parse(response.body).dig(0, "target")
    expect(target).to include("package_name" => "kz.duel.app", "sha256_cert_fingerprints" => %w[AA:BB CC:DD])
  end
end
