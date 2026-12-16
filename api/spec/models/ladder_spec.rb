require "rails_helper"

RSpec.describe Ladder, type: :model do
  let(:ladder) { create(:ladder, reach: 2) }
  # a b c d e — positions 1..5
  let!(:players) { Array.new(5) { create(:user) }.each { |u| ladder.join!(u) } }
  let(:a) { players[0] }
  let(:b) { players[1] }
  let(:c) { players[2] }
  let(:d) { players[3] }
  let(:e) { players[4] }

  def order = ladder.rungs.reload.map(&:user)
  def position(user) = ladder.rungs.find_by!(user: user).position

  def challenge(from, to, **attrs)
    create(:challenge, challenger: from, opponent: to, ladder: ladder, **attrs)
  end

  def play(challenge, winner:)
    challenge.update!(status: :accepted, accepted_at: Time.current)
    challenge.update!(status: :played)
    match = create(:match, :confirmed, challenge: challenge, sport: ladder.sport,
                                       player1: challenge.challenger, player2: challenge.opponent, winner: winner)
    RatingRecalculator.call(match)
    match
  end

  def moves(user) = user.notifications.kind_ladder_moved.map { |n| [ n.data["result"], n.data["position"] ] }

  it "puts a newcomer at the bottom, once" do
    newcomer = create(:user)
    ladder.join!(newcomer)
    ladder.join!(newcomer)

    expect(position(newcomer)).to eq 6
    expect(ladder.rungs.count).to eq 6
  end

  it "closes the gap when somebody leaves, and calls off their open challenge" do
    open = challenge(d, c)
    ladder.leave!(c)

    expect(order).to eq [ a, b, d, e ]
    expect(open.reload).to be_status_cancelled
    expect(d.notifications.kind_challenge_cancelled.count).to eq 1
  end

  describe "who may challenge whom" do
    it "allows up to reach places above, and nobody below" do
      expect(ladder.refusal(e, c)).to be_nil
      expect(ladder.refusal(e, b)).to eq :ladder_out_of_reach
      expect(ladder.refusal(c, e)).to eq :ladder_out_of_reach
      expect(ladder.refusal(create(:user), e)).to eq :ladder_not_on_it
      expect(ladder.refusal(e, create(:user))).to eq :ladder_opponent_not_on_it
    end

    it "refuses a player who is away, and anyone already in a ladder challenge" do
      ladder.rungs.find_by!(user: d).update!(away_until: 3.days.from_now)
      expect(ladder.refusal(e, d)).to eq :ladder_away

      challenge(c, b)
      expect(ladder.refusal(e, c)).to eq :ladder_busy
      expect(ladder.refusal(d, b)).to eq :ladder_busy
    end

    it "brings a player who was away back when they challenge somebody" do
      ladder.rungs.find_by!(user: e).update!(away_until: 3.days.from_now)
      challenge(e, d)

      expect(ladder.rungs.find_by!(user: e)).not_to be_away
    end

    it "lets an agreed game that nobody recorded stop holding them after a fortnight" do
      challenge(c, b).update!(status: :accepted, accepted_at: 15.days.ago)
      expect(ladder.refusal(d, c)).to be_nil
    end

    it "says why on the challenge itself, in words" do
      bad = build(:challenge, challenger: e, opponent: a, ladder: ladder)
      I18n.with_locale(:ru) do
        expect(bad).to be_invalid
        expect(bad.errors.full_messages.join).to include "не больше 2"
      end
    end
  end

  describe "settling" do
    it "moves a winning challenger into the place, everybody between one down, and tells the two" do
      play(challenge(e, c), winner: e)

      expect(order).to eq [ a, b, e, c, d ]
      expect(moves(e)).to eq [ [ "won", 3 ] ]
      expect(moves(c)).to eq [ [ "lost", 4 ] ]
      expect(moves(d)).to be_empty
    end

    it "changes nothing when the challenger loses" do
      play(challenge(e, c), winner: c)

      expect(order).to eq [ a, b, c, d, e ]
      expect(moves(e)).to be_empty
    end

    it "hands the place over without a game when the challenge is declined, lapses, or the defender calls it off" do
      challenge(e, d).update!(status: :declined)
      expect(order).to eq [ a, b, c, e, d ]

      lapsed = challenge(e, c, proposed_at: 8.days.ago)
      ChallengeExpiryJob.perform_now(lapsed.id)
      expect(order).to eq [ a, b, e, c, d ]
      expect(moves(c)).to eq [ [ "walkover_lost", 4 ] ]

      called_off = challenge(e, a)
      called_off.update!(status: :accepted, accepted_at: Time.current)
      called_off.update!(status: :cancelled, cancelled_by: a)
      expect(order).to eq [ e, a, b, c, d ]
    end

    it "does not move anybody when the challenger takes it back" do
      taken_back = challenge(e, d)
      taken_back.update!(status: :cancelled, cancelled_by: e)

      expect(order).to eq [ a, b, c, d, e ]
      expect(taken_back.reload.ladder_settled_at).to be_present
    end

    it "moves once, however many times it is asked to" do
      match = play(challenge(e, c), winner: e)
      ladder.settle(match.challenge)
      RatingRecalculator.call(match)

      expect(order).to eq [ a, b, e, c, d ]
      expect(moves(e).size).to eq 1
    end
  end

  it "gives a ladder challenge a week to be answered" do
    lapsing = challenge(e, d)
    expect(lapsing.expires_at).to be_within(1.second).of(lapsing.proposed_at + 7.days)

    lapsing.update_columns(proposed_at: 8.days.ago)
    expect(Challenge.past_expiry).to include lapsing
  end

  it "can be sorted by rating by the operator" do
    e.rating_for(ladder.sport).update!(mu: 1900.0)
    ladder.seed_by_rating!

    expect(order.first).to eq e
    expect(ladder.rungs.reload.map(&:position)).to eq [ 1, 2, 3, 4, 5 ]
  end

  it "drops a player who is suspended, so nobody climbs past an empty place" do
    c.suspend!("spam")

    expect(order).to eq [ a, b, d, e ]
  end

  describe "what the review found" do
    it "refuses a time on a ladder challenge, so a challenger cannot make it lapse minutes later" do
      bad = build(:challenge, challenger: e, opponent: d, ladder: ladder, scheduled_for: 2.minutes.from_now)
      expect(bad).to be_invalid

      lapsing = challenge(e, d)
      lapsing.update_columns(scheduled_for: 1.minute.ago)
      expect(Challenge.past_expiry).not_to include lapsing
      expect(lapsing.expires_at).to be_within(1.second).of(lapsing.proposed_at + 7.days)
    end

    it "refuses a ladder that does not exist with a message, not a crash" do
      bad = build(:challenge, challenger: e, opponent: d, ladder_id: 0)
      expect(bad).to be_invalid
    end

    it "lets a played challenge stand when somebody leaves, and only the ladder lets go of it" do
      played = challenge(e, d)
      played.update!(status: :accepted, accepted_at: Time.current)
      played.update!(status: :played)
      match = create(:match, challenge: played, sport: ladder.sport, player1: e, player2: d, winner: e)

      ladder.leave!(d)

      expect(played.reload).to be_status_played
      expect(played.ladder_settled_at).to be_present
      expect(match.reload).to be_status_reported
    end

    it "climbs past a player who blocked you, rather than letting the block keep their place" do
      Block.create!(blocker: d, blocked: e)
      # e is 5th, reach 2: d (4th) does not count, so b (2nd) is within reach
      expect(ladder.refusal(e, b)).to be_nil
      expect(ladder.refusal(e, d)).to eq :ladder_opponent_not_on_it
      expect(ladder.refusal(e, a)).to eq :ladder_out_of_reach
    end

    it "does not let blocking the players above bring the top within reach" do
      # e is 5th, reach 2. Blocking d and c (4th, 3rd) used to make them not
      # count, so a (1st) came within reach; now they still count.
      [ d, c ].each { |u| e.block!(u) }

      expect(ladder.refusal(e, a)).to eq :ladder_out_of_reach
      expect(ladder.refusal(e, b)).to eq :ladder_out_of_reach
    end

    it "does not move the ladder for a match played long after the challenge stopped holding anybody" do
      late = challenge(e, d)
      late.update!(status: :accepted, accepted_at: 20.days.ago)
      late.update!(status: :played)
      match = create(:match, :confirmed, challenge: late, sport: ladder.sport, player1: e, player2: d, winner: e)
      RatingRecalculator.call(match)

      expect(order).to eq [ a, b, c, d, e ]
    end
  end
end
