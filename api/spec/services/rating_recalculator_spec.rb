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

  describe "the same pair, again and again" do
    it "moves ratings for the first few games of a pair in a week, then records the rest without" do
      # Taking turns, so the gap cap never steps in first.
      results = Array.new(RatingRecalculator::MAX_RATED_PER_PAIR + 1) do |i|
        match = build_match(winner: i.even? ? alice : bob)
        described_class.call(match)
        match.reload.rating_outcome
      end

      expect(results).to eq [ "applied" ] * RatingRecalculator::MAX_RATED_PER_PAIR + [ "skipped_repeat" ]
      expect(rating(alice).reload.matches_played).to eq RatingRecalculator::MAX_RATED_PER_PAIR
    end

    it "counts again once the week has passed" do
      RatingRecalculator::MAX_RATED_PER_PAIR.times { |i| described_class.call(build_match(winner: i.even? ? alice : bob)) }

      travel(RatingRecalculator::PAIR_WINDOW + 1.day) do
        match = build_match(winner: bob)
        expect(described_class.call(match)).to be true
      end
    end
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

  # Glicko-2 scales an opponent's influence by that opponent's deviation, g(RD),
  # so a settled player is already protected from someone whose level is
  # unknown: about 7 points instead of 10 at RD 60 against RD 350. This is why a
  # self-assessed starting point is safe: no extra damping needed.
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

      expect(against_provisional.abs).to be < (against_settled.abs * 0.8)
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

  describe "what the match keeps" do
    before { set_ratings(1500.0, 1600.0) }

    it "records both players before and after, which is where a +12 comes from" do
      match = build_match(winner: alice)
      described_class.call(match)

      change = match.reload.rating_changes["player1"]
      expect(change["mu_before"]).to eq 1500.0
      expect(change["mu_after"]).to eq rating(alice).reload.mu
      expect(change["rd_before"]).to eq 350.0
      expect(match.rating_changes["player2"]["mu_after"]).to eq rating(bob).reload.mu
    end

    it "shows the delta only for a player whose score was already public" do
      rating(alice).update!(matches_played: Rating::PROVISIONAL_AFTER)
      match = build_match(winner: alice)
      described_class.call(match)
      match.reload

      expected = Ntrp.scale_delta(rating(alice).reload.mu - 1500)
      expect(match.rating_delta(:player1)).to eq expected
      expect(expected).to be > 0
      expect(match.rating_delta(:player2)).to be_nil
    end

    it "sends the deltas to clients" do
      rating(alice).update!(matches_played: Rating::PROVISIONAL_AFTER)
      match = build_match(winner: alice)
      described_class.call(match)

      deltas = JSON.parse(MatchSerializer.new(match.reload).serialize)["rating_deltas"]
      expect(deltas["player1"]).to be > 0
      expect(deltas["player2"]).to be_nil
    end

    it "stamps when each rating last moved" do
      match = build_match(winner: alice)
      described_class.call(match)

      expect(rating(alice).reload.last_rated_at).to be_within(1.second).of(match.played_at)
    end

    it "leaves the stamp alone when the gap cap freezes the ratings" do
      set_ratings(1500.0, 2000.0)
      described_class.call(build_match(winner: alice))

      expect(rating(alice).reload.last_rated_at).to be_nil
    end
  end

  describe "a player back after a long absence" do
    it "moves further than one who played last week, because the system is less sure" do
      set_ratings(1500.0, 1500.0)
      [ alice, bob ].each { |u| rating(u).update!(rd: 60.0, matches_played: 20) }
      rating(alice).update!(last_rated_at: 2.years.ago)
      rating(bob).update!(last_rated_at: 1.week.ago)

      described_class.call(build_match(winner: alice))

      alice_gain = rating(alice).reload.mu - 1500.0
      bob_loss   = 1500.0 - rating(bob).reload.mu
      expect(alice_gain).to be > bob_loss * 2
    end
  end

  # Until 13 October 2026 the recalculator fed 1500 and 350 to the gem as if
  # they were already on Glicko-2's internal scale, and every rating moved by
  # the wrong amount. These pin the conversion to Glickman's own numbers.
  describe "the Glicko-2 scale" do
    it "moves two settled, equal players by about ten points" do
      [ alice, bob ].each { |u| rating(u).update!(mu: 1500.0, rd: 60.0) }
      described_class.call(build_match(winner: alice))

      expect(rating(alice).reload.mu).to be_within(1).of(1510)
      expect(rating(bob).reload.mu).to be_within(1).of(1490)
      expect(rating(alice).rd).to be_within(1).of(60)
    end

    it "moves two new players by about 160 and narrows their deviation to about 290" do
      described_class.call(build_match(winner: alice))

      expect(rating(alice).reload.mu).to be_within(2).of(1662)
      expect(rating(alice).rd).to be_within(2).of(290)
    end

    it "agrees with the gem on Glickman's worked example" do
      seed = Struct.new(:name, :rating, :rating_deviation, :volatility)
      me = seed.new(:me, 1500, 200, 0.06)
      period = Glicko2::RatingPeriod.from_objs(
        [ me, seed.new(:a, 1400, 30, 0.06), seed.new(:b, 1550, 100, 0.06), seed.new(:c, 1700, 300, 0.06) ]
      )
      opponents = period.players.map(&:obj).drop(1)
      period.game([ me, opponents[0] ], [ 1, 2 ])
      period.game([ me, opponents[1] ], [ 2, 1 ])
      period.game([ me, opponents[2] ], [ 2, 1 ])
      mu, rd = period.generate_next(0.5).player(me).rating.to_glicko_rating

      expect(mu).to be_within(0.1).of(1464.06)
      expect(rd).to be_within(0.1).of(151.52)
    end
  end
end
