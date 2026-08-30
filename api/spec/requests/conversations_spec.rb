require "rails_helper"

RSpec.describe "Conversations", type: :request do
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  describe "POST /conversations/with/:user_id" do
    it "opens a request anyone can start" do
      post "/conversations/with/#{bob.id}", headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:ok)
      expect(json["conversation"]["status"]).to eq "requested"
      expect(json["conversation"]["can_send"]).to be true
    end

    it "notifies the person on the other end" do
      expect { post "/conversations/with/#{bob.id}", headers: auth_headers_for(alice), as: :json }
        .to change { bob.notifications.count }.by(1)
    end

    it "is idempotent" do
      headers = auth_headers_for(alice)
      post "/conversations/with/#{bob.id}", headers: headers, as: :json
      first_id = json["conversation"]["id"]

      expect { post "/conversations/with/#{bob.id}", headers: headers, as: :json }
        .not_to change(Conversation, :count)
      expect(json["conversation"]["id"]).to eq first_id
    end

    it "refuses a blocked pair" do
      create(:block, blocker: bob, blocked: alice)

      post "/conversations/with/#{bob.id}", headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "refuses chatting with yourself" do
      post "/conversations/with/#{alice.id}", headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "the message-first gate" do
    let(:convo) { create(:conversation, requester_user: alice, recipient_user: bob) }

    it "lets the requester open with a message" do
      post "/conversations/#{convo.id}/messages",
           params: { message: { body: "Сыграем?" } }, headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:created)
    end

    it "keeps the recipient from replying before they accept" do
      post "/conversations/#{convo.id}/messages",
           params: { message: { body: "Давай" } }, headers: auth_headers_for(bob), as: :json

      expect(response).not_to have_http_status(:created)
      expect(convo.messages.count).to eq 0
    end

    it "opens up once accepted" do
      patch "/conversations/#{convo.id}/accept", headers: auth_headers_for(bob), as: :json
      expect(response).to have_http_status(:ok)

      post "/conversations/#{convo.id}/messages",
           params: { message: { body: "Давай" } }, headers: auth_headers_for(bob), as: :json

      expect(response).to have_http_status(:created)
    end

    it "lets only the recipient answer the request" do
      patch "/conversations/#{convo.id}/accept", headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "shuts the door on decline" do
      patch "/conversations/#{convo.id}/decline", headers: auth_headers_for(bob), as: :json

      post "/conversations/#{convo.id}/messages",
           params: { message: { body: "Ну пожалуйста" } }, headers: auth_headers_for(alice), as: :json

      expect(response).not_to have_http_status(:created)
    end
  end

  describe "a block landing on a conversation that already exists" do
    let!(:convo) { create(:conversation, :accepted, requester_user: alice, recipient_user: bob) }

    before { create(:block, blocker: bob, blocked: alice) }

    it "stops the blocked person from writing" do
      post "/conversations/#{convo.id}/messages",
           params: { message: { body: "всё равно пишу" } }, headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:forbidden)
      expect(convo.messages.count).to eq 0
    end

    it "stops the blocker from writing too" do
      post "/conversations/#{convo.id}/messages",
           params: { message: { body: "и я" } }, headers: auth_headers_for(bob), as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "reports the conversation as closed in the list" do
      get "/conversations", headers: auth_headers_for(alice), as: :json

      expect(json["conversations"].first["can_send"]).to be false
    end
  end

  describe "GET /conversations" do
    it "reports unread counts and the last message" do
      convo = create(:conversation, :accepted, requester_user: alice, recipient_user: bob)
      create(:message, conversation: convo, sender: bob, body: "Первое")
      create(:message, conversation: convo, sender: bob, body: "Последнее")

      get "/conversations", headers: auth_headers_for(alice), as: :json

      row = json["conversations"].first
      expect(row["unread_count"]).to eq 2
      expect(row["last_message"]["body"]).to eq "Последнее"
      expect(row["other_user"]["id"]).to eq bob.id
    end

    it "counts nothing as unread for the person who wrote it" do
      convo = create(:conversation, :accepted, requester_user: alice, recipient_user: bob)
      create(:message, conversation: convo, sender: alice)

      get "/conversations", headers: auth_headers_for(alice), as: :json

      expect(json["conversations"].first["unread_count"]).to eq 0
    end

    it "costs the same number of queries however many conversations are listed" do
      headers = auth_headers_for(alice)

      2.times do
        convo = create(:conversation, :accepted, requester_user: alice, recipient_user: create(:user))
        create(:message, conversation: convo, sender: convo.other_user(alice))
      end
      small = count_queries { get "/conversations", headers: headers, as: :json }

      6.times do
        convo = create(:conversation, :accepted, requester_user: alice, recipient_user: create(:user))
        create(:message, conversation: convo, sender: convo.other_user(alice))
      end
      large = count_queries { get "/conversations", headers: headers, as: :json }

      expect(json["conversations"].size).to eq 8
      expect(large).to eq small
    end
  end

  describe "POST /conversations/:id/read" do
    it "clears the unread count for the reader only" do
      convo = create(:conversation, :accepted, requester_user: alice, recipient_user: bob)
      create(:message, conversation: convo, sender: bob)

      post "/conversations/#{convo.id}/read", headers: auth_headers_for(alice), as: :json

      expect(json["conversation"]["unread_count"]).to eq 0
      expect(convo.unread_count_for(bob)).to eq 0
    end
  end

  it "keeps strangers out of someone else's conversation" do
    convo = create(:conversation, :accepted, requester_user: alice, recipient_user: bob)

    get "/conversations/#{convo.id}", headers: auth_headers_for(create(:user)), as: :json

    expect(response).to have_http_status(:not_found)
  end
end
