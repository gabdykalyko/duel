require "rails_helper"

RSpec.describe RatingRecalculator do
  let(:sport)  { Sport.find_by!(slug: "tennis") }
  let(:alice)  { create(:user) }
  let(:bob)    { create(:user) }

  def rating(user) = user.rating_for(sport)

  def build_match(winner:, status: :confirmed)
    create(:match,
           sport: sport, player1: alice, player2: bob,
           winner: winner, reporter: alice,
           status: status,
           confirmed_at: (status == :confirmed ? Time.current : nil))
  end

  def set_ratings(alice_mu, bob_mu)
    rating(alice).update!(mu: alice_mu)
    rating(bob).update!(mu: bob_mu)
  end

  describe "guards" do
    it "does nothing for a match still awaiting confirmation" do
      set_ratings(1500.0, 1520.0)
      match = build_match(winner: alice, status: :reported)

      expect(described_class.call(match)).to be false
      expect(rating(alice).reload.mu).to eq 1500.0
      expect(match.reload).to be_rating_outcome_pending
    end

    it "does nothing for a disputed match" do
      set_ratings(1500.0, 1520.0)
      match = build_match(winner: alice, status: :reported)
      match.update!(status: :disputed)

      expect(described_class.call(match)).to be false
      expect(rating(alice).reload.mu).to eq 1500.0
    end
  end

  describe "a match between evenly matched players" do
    before { set_ratings(1500.0, 1600.0) }

    it "moves the winner up and the loser down" do
      match = build_match(winner: alice)

      expect(described_class.call(match)).to be true
      expect(rating(alice).reload.mu).to be > 1500.0
      expect(rating(bob).reload.mu).to be < 1600.0
    end

    it "moves the ratings the other way when player2 wins" do
      match = build_match(winner: bob)

      described_class.call(match)

      expect(rating(alice).reload.mu).to be < 1500.0
      expect(rating(bob).reload.mu).to be > 1600.0
    end

    it "counts the match for both players" do
      match = build_match(winner: alice)

      expect { described_class.call(match) }
        .to change { rating(alice).reload.matches_played }.from(0).to(1)
        .and change { rating(bob).reload.matches_played }.from(0).to(1)
    end

    it "shrinks the rating deviation now that there is evidence" do
      match = build_match(winner: alice)

      expect { described_class.call(match) }.to change { rating(alice).reload.rd }
      expect(rating(alice).reload.rd).to be < 350.0
    end

    it "records that the rating was applied" do
      match = build_match(winner: alice)

      described_class.call(match)

      expect(match.reload).to be_rating_outcome_applied
    end
  end

  describe "running twice" do
    before { set_ratings(1500.0, 1600.0) }

    it "moves the ratings once, however many times it is called" do
      match = build_match(winner: alice)

      described_class.call(match)
      after_first = rating(alice).reload.mu

      expect(described_class.call(match)).to be false
      expect(rating(alice).reload.mu).to eq after_first
    end

    it "counts the match once" do
      match = build_match(winner: alice)

      3.times { described_class.call(match) }

      expect(rating(alice).reload.matches_played).to eq 1
      expect(rating(bob).reload.matches_played).to eq 1
    end

    it "does not re-run a match the cap already skipped" do
      set_ratings(1500.0, 1901.0)
      match = build_match(winner: alice)
      described_class.call(match)

      # Ratings can drift apart or together between the two calls; the outcome
      # is already recorded either way.
      set_ratings(1500.0, 1600.0)
      expect(described_class.call(match)).to be false
      expect(rating(alice).reload.mu).to eq 1500.0
    end
  end

  # Glicko-2 scales an opponent's influence by that opponent's deviation, so a
  # settled player is already protected from someone whose level is unknown.
  # This is why a self-assessed starting point is safe: no extra damping needed.
  describe "meeting a player the system knows nothing about" do
    def move_of_veteran(opponent_rd:, veteran_wins: true)
      rating(alice).update!(mu: 1600.0, rd: 60.0)
      rating(bob).update!(mu: 1600.0, rd: opponent_rd)
      described_class.call(build_match(winner: veteran_wins ? alice : bob))
      (rating(alice).reload.mu - 1600.0).round(1)
    end

    it "moves a settled player far less than a match against an equally settled one" do
      against_settled    = move_of_veteran(opponent_rd: 60.0)
      against_provisional = move_of_veteran(opponent_rd: 350.0)

      expect(against_provisional.abs).to be < (against_settled.abs / 2)
    end

    it "damps a loss to an unknown player just as much as a win over one" do
      expect(move_of_veteran(opponent_rd: 350.0, veteran_wins: false).abs)
        .to be < move_of_veteran(opponent_rd: 60.0, veteran_wins: false).abs
    end
  end

  describe "the +400 mu anti-sandbag cap" do
    it "leaves both ratings alone when the gap is wider than the cap" do
      set_ratings(1500.0, 1901.0)
      match = build_match(winner: alice)

      expect(described_class.call(match)).to be false
      expect(rating(alice).reload.mu).to eq 1500.0
      expect(rating(bob).reload.mu).to eq 1901.0
    end

    it "does not count the match towards either player's total" do
      set_ratings(1500.0, 1901.0)
      match = build_match(winner: alice)

      described_class.call(match)

      expect(rating(alice).reload.matches_played).to eq 0
      expect(rating(bob).reload.matches_played).to eq 0
    end

    it "records why the rating did not move, so clients can say so" do
      set_ratings(1500.0, 1901.0)
      match = build_match(winner: alice)

      described_class.call(match)

      expect(match.reload).to be_rating_outcome_skipped_gap
    end

    it "still rates a gap sitting exactly on the cap" do
      set_ratings(1500.0, 1900.0)
      match = build_match(winner: alice)

      expect(described_class.call(match)).to be true
      expect(match.reload).to be_rating_outcome_applied
    end

    it "applies in both directions" do
      set_ratings(1901.0, 1500.0)
      match = build_match(winner: alice)

      expect(described_class.call(match)).to be false
    end
  end
end
