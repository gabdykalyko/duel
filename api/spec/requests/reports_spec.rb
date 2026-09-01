require "rails_helper"

RSpec.describe "Reports", type: :request do
  let(:reporter) { create(:user) }
  let(:target)   { create(:user) }
  let(:headers)  { auth_headers_for(reporter) }

  describe "POST /reports" do
    it "files a report" do
      post "/reports",
           params: { user_id: target.id, reason: "no_show", details: "Не пришёл" },
           headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(json["report"]["reason"]).to eq("no_show")
      expect(json["report"]["reported"]["id"]).to eq(target.id)
      expect(json["blocked"]).to be false
      expect(Report.last.reporter).to eq(reporter)
    end

    it "blocks in the same request when asked" do
      post "/reports",
           params: { user_id: target.id, reason: "harassment", block: true },
           headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(json["blocked"]).to be true
      expect(reporter.reload.blocked?(target)).to be true
    end

    it "leaves the reported player none the wiser" do
      post "/reports", params: { user_id: target.id, reason: "spam" }, headers: headers, as: :json

      expect(target.notifications).to be_empty
    end

    it "tells the operator" do
      admin = create(:user, admin: true)

      post "/reports", params: { user_id: target.id, reason: "spam" }, headers: headers, as: :json

      notification = admin.notifications.last
      expect(notification.kind).to eq("report_filed")
      expect(notification.data["reason"]).to eq("spam")
      expect(notification.data["report_id"]).to eq(Report.last.id)
    end

    it "refuses an unknown reason instead of raising" do
      post "/reports", params: { user_id: target.id, reason: "sandbagging" }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["error"]).to be_present
      expect(Report.count).to eq(0)
    end

    it "refuses reporting yourself" do
      post "/reports", params: { user_id: reporter.id, reason: "spam" }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(Report.count).to eq(0)
    end

    it "refuses a second open report about the same player" do
      create(:report, reporter: reporter, reported: target)

      post "/reports", params: { user_id: target.id, reason: "spam" }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["errors"].join).to be_present
      expect(Report.count).to eq(1)
    end

    it "answers 404 for a player who is not there" do
      post "/reports", params: { user_id: 0, reason: "spam" }, headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "needs an account" do
      post "/reports", params: { user_id: target.id, reason: "spam" }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "answers in the reporter's language" do
      reporter.update!(locale: "ru")

      post "/reports", params: { user_id: reporter.id, reason: "spam" }, headers: headers, as: :json

      expect(json["error"]).to eq("На себя пожаловаться нельзя")
    end
  end

  describe "GET /reports" do
    it "lists only your own" do
      mine = create(:report, reporter: reporter, reported: target)
      create(:report, reported: target)

      get "/reports", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(json["reports"].map { |r| r["id"] }).to eq([ mine.id ])
    end
  end
end
