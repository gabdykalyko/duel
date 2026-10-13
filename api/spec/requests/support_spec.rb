require "rails_helper"

RSpec.describe "Writing to the developer", type: :request do
  let!(:developer) { create(:user, first_name: "Разработчик", admin: true) }
  let(:player) { create(:user, locale: "kk") }

  it "says there is somebody to write to, and who" do
    get "/support", headers: auth_headers_for(player), as: :json

    expect(json["available"]).to be true
    expect(json["contact"]["id"]).to eq developer.id
  end

  it "opens a conversation at once, greeted in the player's language, with no one-message limit" do
    headers = auth_headers_for(player)
    post "/support/conversation", headers: headers, as: :json
    id = json["conversation"]["id"]

    convo = Conversation.find(id)
    expect(convo).to be_status_accepted
    expect(convo.messages.first.sender).to eq developer
    expect(convo.messages.first.body).to start_with "Сәлем!"

    2.times do
      post "/conversations/#{id}/messages", params: { message: { body: "сұрақ" } }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
    end

    get "/conversations", headers: headers, as: :json
    expect(json["conversations"].find { |c| c["id"] == id }["support"]).to be true
  end

  it "opens the same conversation again, without a second greeting" do
    headers = auth_headers_for(player)
    2.times { post "/support/conversation", headers: headers, as: :json }

    expect(Conversation.involving(player).count).to eq 1
    expect(Message.where(sender: developer).count).to eq 1
  end

  it "prefers SUPPORT_USER_ID over the first admin" do
    other = create(:user)
    stub_const("ENV", ENV.to_h.merge("SUPPORT_USER_ID" => other.id.to_s))

    get "/support", headers: auth_headers_for(player), as: :json
    expect(json["contact"]["id"]).to eq other.id
  end

  it "is not offered when there is nobody, or to the developer themselves, or across a block" do
    get "/support", headers: auth_headers_for(developer), as: :json
    expect(json["available"]).to be false

    Block.create!(blocker: developer, blocked: player)
    post "/support/conversation", headers: auth_headers_for(player), as: :json
    expect(response).to have_http_status(:forbidden)

    developer.update!(admin: false)
    get "/support", headers: auth_headers_for(player), as: :json
    expect(json["available"]).to be false
  end
end
