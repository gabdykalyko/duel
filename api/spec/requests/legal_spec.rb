require "rails_helper"

RSpec.describe "Terms and privacy", type: :request do
  it "says where the database really is, in every language" do
    { "ru" => "Финляндии", "kk" => "Финляндиядағы", "en" => "Finland" }.each do |locale, country|
      get "/legal/privacy", headers: { "Accept-Language" => locale }

      sections = json["document"]["sections"]
      expect(sections.values_at(4, 5).map { |s| s["paragraphs"].first }).to all(include(country))
    end
  end

  it "serves both documents to anyone, in the reader's language, with the operator filled in" do
    get "/legal/terms", headers: { "Accept-Language" => "kk" }
    expect(json["document"]).to include("id" => "terms", "version" => Legal::VERSION, "title" => "Пайдаланушы келісімі")

    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("LEGAL_OPERATOR").and_return("Иванов Иван")
    allow(ENV).to receive(:[]).with("LEGAL_EMAIL").and_return("privacy@example.kz")
    get "/legal/privacy", headers: { "Accept-Language" => "ru" }
    text = json["document"]["sections"].flat_map { |s| s["paragraphs"] }.join(" ")
    expect(text).to include("Иванов Иван", "privacy@example.kz")
    expect(text).not_to include("%{")

    get "/legal/cookies"
    expect(response).to have_http_status(:not_found)
  end

  it "has every section in all three languages" do
    Legal::DOCUMENTS.each do |id|
      counts = %w[ru kk en].map { |l| Legal::SOURCE.dig("documents", id, l, "sections").size }
      expect(counts.uniq.size).to eq(1), "#{id}: #{counts}"
    end
  end

  describe "consent" do
    let(:from) { { "id" => 501_001, "first_name" => "Айгерим" } }

    it "is required at sign-in, before Telegram is even opened, and recorded" do
      telegram_sign_in(from, accept_terms: false)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include("соглашение")
      expect(TelegramLogin.count).to eq 0

      telegram_sign_in(from)
      expect(response).to have_http_status(:ok)
      user = User.find_by!(telegram_id: 501_001)
      expect(user.terms_version).to eq Legal::VERSION
      expect(user.terms_accepted_at).to be_present
      expect(json["user"]["terms_current"]).to be true
    end

    it "is asked again when the version changes, and accepted only for the version shown" do
      user = create(:user)
      headers = auth_headers_for(user) # signing in accepts the current version
      # …and then the terms change
      user.update!(terms_version: "2020-01-01")
      get "/me", headers: headers, as: :json
      expect(json["user"]["terms_current"]).to be false

      patch "/me/terms", params: { version: "2020-01-01" }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)

      patch "/me/terms", params: { version: Legal::VERSION }, headers: headers, as: :json
      expect(json["user"]["terms_current"]).to be true
    end
  end
end
