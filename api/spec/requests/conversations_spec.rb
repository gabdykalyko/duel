require "rails_helper"

RSpec.describe "Conversations", type: :request do
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  describe "GET /conversations/:id/messages" do
    it "opens with the latest messages only, and a poll returns at most as many" do
      convo = Conversation.open_by(alice, bob)
      now = Time.current
      rows = Array.new(Conversation::HISTORY + 5) do |i|
        { conversation_id: convo.id, sender_id: alice.id, body: "m#{i}", created_at: now + i.seconds, updated_at: now }
      end
      Message.insert_all!(rows)
      first_id = convo.messages.first.id

      get "/conversations/#{convo.id}/messages", headers: auth_headers_for(bob), as: :json
      expect(json["messages"].size).to eq Conversation::HISTORY
      expect(json["messages"].last["body"]).to eq "m#{Conversation::HISTORY + 4}"

      get "/conversations/#{convo.id}/messages", params: { after_id: first_id - 1 }, headers: auth_headers_for(bob)
      expect(json["messages"].size).to eq Conversation::HISTORY
      expect(json["messages"].first["body"]).to eq "m0"
    end
  end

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

  describe "writing to somebody" do
    let(:convo) { create(:conversation, requester_user: alice, recipient_user: bob) }

    def write(body, as:)
      post "/conversations/#{convo.id}/messages",
           params: { message: { body: body } }, headers: auth_headers_for(as), as: :json
    end

    it "lets you open with a message" do
      write("Сыграем?", as: alice)

      expect(response).to have_http_status(:created)
    end

    # No button, no second inbox: the answer is the acceptance.
    it "lets the person written to answer straight away" do
      write("Сыграем?", as: alice)

      write("Давай", as: bob)

      expect(response).to have_http_status(:created)
      expect(convo.reload).to be_status_accepted
    end

    it "opens both directions once they have answered" do
      write("Сыграем?", as: alice)
      write("Давай", as: bob)

      write("В шесть?", as: alice)

      expect(response).to have_http_status(:created)
    end

    # The one rule that survives, and it never shows up in the interface.
    it "stops a second message before there has been an answer" do
      write("Сыграем?", as: alice)

      write("Ну что?", as: alice)

      expect(response).to have_http_status(:forbidden)
      expect(convo.reload.messages.count).to eq 1
    end

    it "reports that in the list, so the client can grey the box out" do
      write("Сыграем?", as: alice)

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
