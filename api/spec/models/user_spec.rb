require "rails_helper"

RSpec.describe User, type: :model do
  let(:tennis) { Sport.find_by!(slug: "tennis") }

  it "has a valid factory" do
    expect(build(:user)).to be_valid
  end

  describe "locale" do
    it "accepts the three shipped languages" do
      User::AVAILABLE_LOCALES.each { |l| expect(build(:user, locale: l)).to be_valid }
    end

    it "rejects anything else" do
      expect(build(:user, locale: "de")).to be_invalid
    end
  end

  describe "signup" do
    it "seeds a default rating in every active sport" do
      inactive = create(:sport, active: false)
      extra    = create(:sport)

      user = create(:user)

      expect(user.sports).to include(tennis, extra)
      expect(user.sports).not_to include(inactive)
    end

    it "starts everyone at 1500 with a wide-open deviation" do
      rating = create(:user).rating_for(tennis)

      expect(rating.mu).to eq 1500.0
      expect(rating.rd).to eq 350.0
      expect(rating.matches_played).to eq 0
    end
  end

  describe "#rating_for" do
    it "returns the same row instead of creating a second one" do
      user = create(:user)

      expect { 2.times { user.rating_for(tennis) } }.not_to change(Rating, :count)
    end

    it "creates one on demand for a sport added after signup" do
      user = create(:user)
      new_sport = create(:sport)

      expect { user.rating_for(new_sport) }.to change { user.ratings.count }.by(1)
    end
  end

  describe "blocking" do
    let(:alice) { create(:user) }
    let(:bob)   { create(:user) }

    before { create(:block, blocker: alice, blocked: bob) }

    it "knows which way the block points" do
      expect(alice.blocked?(bob)).to be true
      expect(bob.blocked?(alice)).to be false
      expect(bob.blocked_by?(alice)).to be true
      expect(alice.blocked_by?(bob)).to be false
    end

    it "hides the pair from each other in both directions" do
      expect(alice.hidden_user_ids).to include(bob.id)
      expect(bob.hidden_user_ids).to include(alice.id)
    end

    it "leaves everyone else visible" do
      expect(alice.hidden_user_ids).not_to include(create(:user).id)
    end

    it "lists each hidden user once even when both sides blocked" do
      create(:block, blocker: bob, blocked: alice)

      expect(alice.hidden_user_ids.count(bob.id)).to eq 1
    end
  end

  describe "#full_name" do
    it "joins the parts it has" do
      expect(build(:user, first_name: "Айгуль", last_name: "Серикова").full_name).to eq "Айгуль Серикова"
    end

    it "falls back to the first name alone" do
      expect(build(:user, first_name: "Айгуль", last_name: nil).full_name).to eq "Айгуль"
    end

    it "is nil rather than an empty string when nothing is set" do
      expect(build(:user, first_name: nil, last_name: nil).full_name).to be_nil
    end
  end

  describe "the phone" do
    it "may be one another player typed too, while neither is verified" do
      create(:user, phone: "+77011234567")

      expect(build(:user, phone: "+7 701 123 45 67")).to be_valid
    end

    it "is unique once verified" do
      create(:user, phone: "+77011234567", phone_verified_at: Time.current)

      expect(build(:user, phone: "+77011234567", phone_verified_at: Time.current)).to be_invalid
    end
  end

  describe "#shares_phone_with?" do
    let(:sharer) { create(:user, show_phone_to_opponents: true) }
    let(:other)  { create(:user) }

    it "says no to a stranger, however the toggle is set" do
      expect(sharer.shares_phone_with?(other)).to be false
    end

    it "says no to nobody at all" do
      expect(sharer.shares_phone_with?(nil)).to be false
    end

    it "says no to a challenge that is only proposed" do
      create(:challenge, challenger: other, opponent: sharer, status: :pending)

      expect(sharer.shares_phone_with?(other)).to be false
    end

    it "says yes once the two of them agreed to play" do
      create(:challenge, challenger: other, opponent: sharer, status: :accepted)

      expect(sharer.shares_phone_with?(other)).to be true
    end

    it "says yes after a match on record" do
      create(:match, :confirmed, player1: sharer, player2: other)

      expect(sharer.shares_phone_with?(other)).to be true
    end

    it "says no about a match that was written off" do
      create(:match, player1: sharer, player2: other, status: :voided)

      expect(sharer.shares_phone_with?(other)).to be false
    end

    it "says no when the toggle is off" do
      sharer.update!(show_phone_to_opponents: false)
      create(:challenge, challenger: other, opponent: sharer, status: :accepted)

      expect(sharer.shares_phone_with?(other)).to be false
    end

    it "says no once either of them blocks the other" do
      create(:challenge, challenger: other, opponent: sharer, status: :accepted)
      create(:block, blocker: other, blocked: sharer)

      expect(sharer.shares_phone_with?(other)).to be false
    end

    it "ignores a challenge with somebody else" do
      third = create(:user)
      create(:challenge, challenger: third, opponent: sharer, status: :accepted)

      expect(sharer.shares_phone_with?(other)).to be false
    end
  end

  describe "dependent records" do
    it "takes its ratings, blocks and notifications with it" do
      user = create(:user)
      create(:block, blocker: user)
      create(:notification, user: user)

      expect { user.destroy! }
        .to change(Rating, :count).by(-1)
        .and change(Block, :count).by(-1)
        .and change(Notification, :count).by(-1)
    end
  end
end
