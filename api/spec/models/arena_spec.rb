require "rails_helper"

RSpec.describe Arena, type: :model do
  include ActiveJob::TestHelper

  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:arena) { create(:arena, courts_count: 1) }

  def player(mu) = create(:user).tap { |u| u.rating_for(sport).update!(mu: mu) }
  def on_court = arena.games.status_playing.to_a
  def pair_of(game) = [ game.player1_id, game.player2_id ].sort
  def row(user) = arena.players.find_by!(user: user)

  it "pairs nobody before it starts, then the longest wait with the closest rating" do
    first = player(1500)
    far   = player(2100)
    near  = player(1550)
    [ first, far, near ].each_with_index { |u, i| travel_to(i.minutes.from_now) { arena.check_in!(u) } }
    expect(on_court).to be_empty

    arena.start!
    expect(pair_of(on_court.first)).to eq [ first.id, near.id ].sort
    expect(row(far).state).to eq "waiting"
    expect(first.notifications.kind_arena_paired.last.data).to include("court" => 1, "actor_full_name" => near.full_name)
  end

  it "scores the game, rates it as a confirmed match, and sends the next two to the court" do
    a, b, c = player(1500), player(1500), player(1500)
    arena.start!
    [ a, b, c ].each { |u| arena.check_in!(u) }
    game = on_court.first

    perform_enqueued_jobs { arena.record!(game, [ [ 6, 3 ] ]) }

    match = game.reload.challenge.match
    expect(match).to be_status_confirmed
    expect(match.rating_outcome).to eq "applied"
    expect(match.winner_id).to eq game.player1_id
    expect(row(game.player1).points).to eq Arena::WIN
    expect(row(game.player2).points).to eq Arena::LOSS
    # c waited longest; the loser of the last game is back in the queue behind c
    expect(on_court.first.player1_id).to eq c.id
  end

  it "does not send the same two straight back, if anybody else is waiting" do
    a, b, c = player(1500), player(1500), player(1900)
    arena.start!
    [ a, b ].each { |u| arena.check_in!(u) }
    arena.check_in!(c)
    arena.record!(on_court.first, [ [ 6, 2 ] ])
    arena.record!(on_court.first, [ [ 6, 2 ] ])

    expect(pair_of(on_court.first)).not_to eq [ a.id, b.id ].sort
  end

  it "makes a third win in a row worth more" do
    hot = player(1500)
    others = Array.new(3) { player(1500) }
    arena.start!
    arena.check_in!(hot)
    others.each do |o|
      arena.check_in!(o)
      game = on_court.first
      winner_side = game.player1_id == hot.id ? [ 6, 0 ] : [ 0, 6 ]
      arena.record!(game, [ winner_side ])
      arena.pause!(o, true)
    end

    expect(row(hot)).to have_attributes(wins: 3, streak: 3, points: Arena::WIN * 2 + Arena::WIN_ON_FIRE)
  end

  it "never sends two people who blocked each other to one court" do
    a, b = player(1500), player(1500)
    Block.create!(blocker: a, blocked: b)
    arena.start!
    [ a, b ].each { |u| arena.check_in!(u) }
    expect(on_court).to be_empty

    c = player(1500)
    arena.check_in!(c)
    expect(pair_of(on_court.first)).to eq [ a.id, c.id ].sort
  end

  it "skips a player on a break, and a cancelled game counts for nobody" do
    a, b, c = player(1500), player(1500), player(1500)
    arena.start!
    arena.check_in!(a)
    arena.check_in!(b)
    arena.check_in!(c)
    arena.pause!(c, true)
    game = on_court.first

    arena.cancel!(game)
    expect(game.reload).to be_status_cancelled
    expect(row(a).points + row(b).points).to eq 0
    expect(on_court.flat_map { |g| [ g.player1_id, g.player2_id ] }).not_to include c.id
  end

  it "refuses a score with no winner" do
    arena.start!
    2.times { arena.check_in!(player(1500)) }
    expect { arena.record!(on_court.first, [ [ 6, 4 ], [ 4, 6 ] ]) }.to raise_error(ArgumentError)
  end

  it "closes with places, lapsing what is still on court, and tells everyone" do
    a, b, c = player(1500), player(1500), player(1500)
    arena.start!
    [ a, b, c ].each { |u| arena.check_in!(u) }
    first = on_court.first
    arena.record!(first, [ [ 6, 1 ] ])
    winner = User.find(first.player1_id)

    expect(arena.finish!).to be false # not by itself before the grace period
    arena.finish!(force: true)

    expect(arena.reload).to be_status_finished
    expect(arena.games.status_playing).to be_empty
    expect(row(winner).final_place).to eq 1
    expect(winner.notifications.kind_arena_finished.last.data).to include("place" => 1, "players" => 3)
  end

  it "is closed by the sweep when the host forgets" do
    arena.start!
    arena.update!(ends_at: 4.hours.ago, starts_at: 6.hours.ago)

    expect(OverdueSweepJob.perform_now[:arenas_to_close]).to eq 1
    perform_enqueued_jobs { OverdueSweepJob.perform_now }
    expect(arena.reload).to be_status_finished
  end
end
