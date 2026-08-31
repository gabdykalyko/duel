require "rails_helper"

RSpec.describe Conversation, type: :model do
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  it "has a valid factory" do
    expect(build(:conversation)).to be_valid
  end

  describe ".between" do
    it "always stores the lower user id first, whoever starts it" do
      from_alice = described_class.between(alice, bob)
      from_bob   = described_class.between(bob, alice)

      expect(from_alice.user1_id).to eq [ alice.id, bob.id ].min
      expect(from_alice.user2_id).to eq [ alice.id, bob.id ].max
      expect(from_bob.user1_id).to eq from_alice.user1_id
    end

    it "finds the existing row on the second call, regardless of direction" do
      first = described_class.between(alice, bob)
      first.update!(requester: alice, status: :requested)

      expect(described_class.between(bob, alice)).to eq first
    end

    it "refuses a conversation with yourself" do
      expect(described_class.between(alice, alice)).to be_nil
    end
  end

  describe ".allowed_between?" do
    it "allows two strangers" do
      expect(described_class.allowed_between?(alice, bob)).to be true
    end

    it "refuses when the initiator has blocked the target" do
      create(:block, blocker: alice, blocked: bob)

      expect(described_class.allowed_between?(alice, bob)).to be false
    end

    it "refuses when the target has blocked the initiator" do
      create(:block, blocker: bob, blocked: alice)

      expect(described_class.allowed_between?(alice, bob)).to be false
    end
  end

  describe "validations" do
    it "rejects an out-of-order user pair" do
      lower, higher = [ alice, bob ].minmax_by(&:id)
      convo = described_class.new(user1: higher, user2: lower, requester: higher)

      expect(convo).to be_invalid
      expect(convo.errors).to be_of_kind(:user1, :must_be_smaller_id)
    end

    it "rejects a requester who is not in the conversation" do
      convo = build(:conversation, requester: create(:user))

      expect(convo).to be_invalid
      expect(convo.errors).to be_of_kind(:requester, :must_be_a_participant)
    end

    it "allows only one conversation per pair" do
      create(:conversation, requester_user: alice, recipient_user: bob)
      duplicate = build(:conversation, requester_user: alice, recipient_user: bob)

      expect(duplicate).to be_invalid
    end
  end

  describe "#can_send_message?" do
    context "before anybody has answered" do
      subject(:convo) { create(:conversation, requester_user: alice, recipient_user: bob) }

      it "lets the person who started it send the opening message" do
        expect(convo.can_send_message?(alice)).to be true
      end

      # The whole of the protection, and it costs no interface: the leaderboard
      # cannot be used to bury somebody in messages they never asked for.
      it "gives them one message, not a flood" do
        create(:message, conversation: convo, sender: alice)

        expect(convo.reload.can_send_message?(alice)).to be false
      end

      it "lets the person written to answer, since answering is accepting" do
        expect(convo.can_send_message?(bob)).to be true
      end

      it "answers the same question without a query when told" do
        expect(convo.can_send_message?(alice, has_messages: true)).to be false
        expect(convo.can_send_message?(alice, has_messages: false)).to be true
      end
    end

    context "once accepted" do
      subject(:convo) { create(:conversation, :accepted, requester_user: alice, recipient_user: bob) }

      it "lets both sides send" do
        expect(convo.can_send_message?(alice)).to be true
        expect(convo.can_send_message?(bob)).to be true
      end
    end

    context "once one side blocks the other" do
      subject(:convo) { create(:conversation, :accepted, requester_user: alice, recipient_user: bob) }

      it "shuts the blocker out" do
        create(:block, blocker: bob, blocked: alice)

        expect(convo.can_send_message?(bob)).to be false
      end

      it "shuts the blocked person out" do
        create(:block, blocker: bob, blocked: alice)

        expect(convo.can_send_message?(alice)).to be false
      end

      it "accepts a precomputed block set instead of querying per call" do
        expect(convo.can_send_message?(alice, blocked_ids: [ bob.id ])).to be false
        expect(convo.can_send_message?(alice, blocked_ids: [])).to be true
      end
    end

    it "refuses anyone who is not a participant" do
      convo = create(:conversation, :accepted, requester_user: alice, recipient_user: bob)

      expect(convo.can_send_message?(create(:user))).to be false
    end
  end

  describe "#recipient and #other_user" do
    subject(:convo) { create(:conversation, requester_user: alice, recipient_user: bob) }

    it "names the side that has to answer the request" do
      expect(convo.recipient).to eq bob
    end

    it "reads the far side from either end" do
      expect(convo.other_user(alice)).to eq bob
      expect(convo.other_user(bob)).to eq alice
    end
  end

  describe "#unread_count_for" do
    subject(:convo) { create(:conversation, :accepted, requester_user: alice, recipient_user: bob) }

    it "counts only what the other side sent and you have not read" do
      create_list(:message, 2, conversation: convo, sender: bob)
      create(:message, conversation: convo, sender: alice)
      create(:message, conversation: convo, sender: bob, read_at: Time.current)

      expect(convo.unread_count_for(alice)).to eq 2
      expect(convo.unread_count_for(bob)).to eq 1
    end
  end

  describe ".involving" do
    it "sorts by most recent message first" do
      old = create(:conversation, requester_user: alice, recipient_user: bob, last_message_at: 2.days.ago)
      new = create(:conversation, requester_user: alice, recipient_user: create(:user), last_message_at: 1.minute.ago)

      expect(described_class.involving(alice).to_a).to eq [ new, old ]
    end
  end
end
