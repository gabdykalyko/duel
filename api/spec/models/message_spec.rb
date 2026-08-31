require "rails_helper"

RSpec.describe Message, type: :model do
  it "has a valid factory" do
    expect(build(:message)).to be_valid
  end

  it "requires a body" do
    expect(build(:message, body: "")).to be_invalid
  end

  it "reads back oldest first" do
    convo = create(:conversation, :accepted)
    older = create(:message, conversation: convo, created_at: 1.hour.ago)
    newer = create(:message, conversation: convo, created_at: 1.minute.ago)

    expect(convo.reload.messages.to_a).to eq [ older, newer ]
  end

  it "refuses a sender who is not in the conversation" do
    message = build(:message, conversation: create(:conversation, :accepted), sender: create(:user))

    expect(message).to be_invalid
    expect(message.errors).to be_of_kind(:sender, :must_be_a_participant)
  end

  it "caps the body length" do
    expect(build(:message, body: "a" * 5001)).to be_invalid
  end

  it "stamps the conversation so the inbox can sort by recency" do
    convo = create(:conversation, :accepted)

    expect { create(:message, conversation: convo) }.to change { convo.reload.last_message_at }.from(nil)
  end

  describe "answering a request" do
    let(:alice) { create(:user) }
    let(:bob)   { create(:user) }
    let(:convo) { create(:conversation, requester_user: alice, recipient_user: bob) }

    it "accepts the conversation, because that is what an answer is" do
      create(:message, conversation: convo, sender: bob)

      expect(convo.reload).to be_status_accepted
    end

    it "leaves it pending when the person who started it writes again" do
      create(:message, conversation: convo, sender: alice)

      expect(convo.reload).to be_status_requested
    end
  end

  it "goes away with its conversation" do
    convo = create(:conversation, :accepted)
    create(:message, conversation: convo)

    expect { convo.destroy! }.to change(Message, :count).by(-1)
  end
end
