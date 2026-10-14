require "rails_helper"

RSpec.describe "Terms and privacy", type: :request do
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
    let(:phone) { "+77011234567" }

    def request_code = post("/otp/request", params: { phone: phone }, as: :json)

    it "is required at sign-in, before the code is spent, and recorded" do
      request_code
      code = otp_mailbox.last_code_for(phone)

      post "/otp/verify", params: { phone: phone, code: code }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include("соглашение")

      post "/otp/verify", params: { phone: phone, code: code, accept_terms: true }, as: :json
      expect(response).to have_http_status(:created)
      user = User.find_by!(phone: phone)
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
