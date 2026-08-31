require "rails_helper"

RSpec.describe "GET /cities", type: :request do
  # The sign-up form needs it before anybody has an account.
  it "opens without one" do
    get "/cities", as: :json

    expect(response).to have_http_status(:ok)
    expect(json["cities"].map { |c| c["value"] }).to include("Алматы")
  end

  it "names the one the product launches in first" do
    get "/cities", as: :json

    expect(json["cities"].first["value"]).to eq "Алматы"
    expect(json["default"]).to eq "Алматы"
  end

  it "lists each city once" do
    get "/cities", as: :json

    values = json["cities"].map { |c| c["value"] }
    expect(values.uniq).to eq values
  end

  # The stored value never changes with the language — the leaderboard filter
  # compares it exactly, so a translated value would simply stop matching.
  it "reads a city in Kazakh while storing the same value" do
    get "/cities", params: { locale: "kk" }

    karaganda = json["cities"].find { |c| c["value"] == "Караганда" }
    expect(karaganda["label"]).to eq "Қарағанды"
  end

  it "leaves a city alone when the name is the same in both" do
    get "/cities", params: { locale: "kk" }

    almaty = json["cities"].find { |c| c["value"] == "Алматы" }
    expect(almaty["label"]).to eq "Алматы"
  end
end
