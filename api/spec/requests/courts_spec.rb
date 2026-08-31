require "rails_helper"

RSpec.describe "GET /courts", type: :request do
  # Public on purpose: the court list is the one thing worth seeing before
  # signing up, and it carries no personal data.
  it "opens without an account" do
    create(:court, name: "Almaty Arena")

    get "/courts", as: :json

    expect(response).to have_http_status(:ok)
    expect(json["courts"].first["name"]).to eq "Almaty Arena"
  end

  it "filters by city" do
    create(:court, name: "Центральный", city: "Алматы")
    create(:court, name: "Северный", city: "Астана")

    get "/courts", params: { city: "Алматы" }

    expect(json["courts"].map { |c| c["name"] }).to eq [ "Центральный" ]
  end

  it "leaves out the ones that closed" do
    create(:court, name: "Закрытый", active: false)

    get "/courts", as: :json

    expect(json["courts"]).to be_empty
  end

  it "hands the client the label the challenge will store" do
    create(:court, name: "Almaty Arena", district: "Медеуский")

    get "/courts", as: :json

    expect(json["courts"].first["label"]).to eq "Almaty Arena · Медеуский"
  end
end
