require "rails_helper"

RSpec.describe ConversationChannel, type: :channel do
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let(:convo) { create(:conversation, :accepted, requester_user: alice, recipient_user: bob) }

  it "lets a participant listen" do
    stub_connection current_user: alice

    subscribe(id: convo.id)

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_for(convo)
  end

  it "turns away somebody who is not in the conversation" do
    stub_connection current_user: create(:user)

    subscribe(id: convo.id)

    expect(subscription).to be_rejected
  end

  it "turns away a conversation that does not exist" do
    stub_connection current_user: alice

    subscribe(id: 0)

    expect(subscription).to be_rejected
  end

  it "carries a new message to the other person" do
    stub_connection current_user: alice
    subscribe(id: convo.id)

    expect { create(:message, conversation: convo, sender: bob, body: "Давай") }
      .to have_broadcasted_to(convo).from_channel(described_class)
      .with { |payload|
        expect(payload[:message][:body]).to eq "Давай"
        expect(payload[:message][:sender_id]).to eq bob.id
        # Whether it is "mine" depends on who is reading; one broadcast
        # reaches both people, so it cannot be in the payload.
        expect(payload[:message]).not_to have_key(:is_mine)
      }
  end
end
