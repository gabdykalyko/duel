require "rails_helper"

RSpec.describe "GET /cities", type: :request do
  # The sign-up form needs it before anybody has an account.
  it "opens without one" do
    get "/cities", as: :json

    expect(response).to have_http_status(:ok)
    expect(json["cities"]).to include("Алматы")
  end

  it "names the one the product launches in first" do
    get "/cities", as: :json

    expect(json["cities"].first).to eq "Алматы"
    expect(json["default"]).to eq "Алматы"
  end

  it "lists each city once" do
    get "/cities", as: :json

    expect(json["cities"].uniq).to eq json["cities"]
  end
end
