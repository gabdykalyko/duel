# «Арена выходного дня» — Lichess's arena on real courts. For a few hours at
# one venue, whoever is free is given an opponent: when a court frees up, the
# player who has waited longest goes on it with the waiting player closest to
# their rating (not the one they just played, if anybody else is waiting).
# Nobody organises a draw and nobody sits out a round.
#
# Points reward playing: a loss is LOSS, a win WIN, and a win from the third in
# a row on WIN_ON_FIRE. The table is points, then wins.
#
# The host, set by the operator in Avo, starts it, enters each score and
# closes it; a host's score is final, so a game becomes a confirmed match at
# once and moves ratings like any other. ArenaCloseJob closes an arena the host
# forgot, CLOSE_AFTER its end, and OverdueSweepJob runs that again if lost.
class Arena < ApplicationRecord
  belongs_to :sport
  belongs_to :host, class_name: "User"
  belongs_to :court, optional: true
  has_many :players, class_name: "Arena::Player", dependent: :destroy
  has_many :games, class_name: "Arena::Game", dependent: :destroy

  enum :status, { scheduled: 0, running: 1, finished: 2 }, prefix: true

  WIN = 2
  WIN_ON_FIRE = 3
  LOSS = 1
  FIRE_AFTER = 2
  CLOSE_AFTER = 3.hours
  COURTS = (1..20)
  DEFAULT_MU = 1500.0

  validates :name, :city, :location, :starts_at, :ends_at, presence: true
  validates :city, inclusion: { in: Cities::ALL }, allow_blank: true
  validates :courts_count, inclusion: { in: COURTS }
  validate :ends_after_it_starts

  before_validation -> { self.location = court.label if court && location.blank? }

  scope :current, -> { where(status: [ :scheduled, :running ]).or(where(status: :finished, finished_at: 2.days.ago..)) }
  # Running and forgotten, or never started at all.
  scope :due_to_close, -> { where(status: [ :scheduled, :running ]).where(ends_at: ...(Time.current - CLOSE_AFTER)) }

  after_create_commit -> { ArenaCloseJob.set(wait_until: ends_at + CLOSE_AFTER).perform_later(id) }

  class NotNow < StandardError; end
  class HostDoesNotPlay < StandardError; end

  # [[6, 4], [7, 5]] from whatever came in, or nil: one to five sets of two
  # whole numbers 0–99. A host's score is final and rated, so nothing loose.
  def self.read_sets(raw)
    return nil unless raw.is_a?(Array) && raw.size.between?(1, 5)

    sets = raw.map do |set|
      next nil unless set.is_a?(Array) && set.size == 2
      games = set.map { |g| g.to_s.match?(/\A\d{1,2}\z/) ? g.to_s.to_i : nil }
      games.all? ? games : nil
    end
    sets.all? ? sets : nil
  end

  def hosted_by?(user) = user && host_id == user.id
  def open_for_check_in? = !status_finished? && Time.current < ends_at
  def pairing? = status_running? && Time.current < ends_at

  # "I'm here." Into the queue at once; paired straight away if it is on.
  # The host enters every score, so the host does not play: nobody marks
  # their own game.
  def check_in!(user)
    raise NotNow, "closed" unless open_for_check_in?
    raise HostDoesNotPlay if hosted_by?(user)

    player = transaction do
      lock!
      found = players.find_by(user: user)
      if found
        found.update!(paused: false, waiting_since: found.waiting_since || (playing?(user) ? nil : Time.current))
        found
      else
        players.create!(user: user, waiting_since: Time.current)
      end
    end
    pair!
    player
  end

  # A break, or going home: out of the queue, points kept.
  def pause!(user, paused)
    player = players.find_by!(user: user)
    transaction do
      lock!
      player.update!(paused: paused, waiting_since: paused || playing?(user) ? player.waiting_since : Time.current)
    end
    pair! unless paused
    player
  end

  # A player who is gone (suspended, deleted) leaves every arena still on:
  # off the queue, and a game they were on is called off, the other player
  # back to the front.
  def withdraw!(user)
    transaction do
      lock!
      players.where(user: user).update_all(paused: true, waiting_since: nil)
      games.status_playing.where("player1_id = :id OR player2_id = :id", id: user.id).find_each do |game|
        game.update!(status: :cancelled, finished_at: Time.current)
        players.where(user_id: game.opponent_id(user.id)).update_all(waiting_since: game.created_at)
      end
    end
    pair!
  end

  def start!
    transaction do
      lock!
      raise NotNow, "already started" unless status_scheduled?

      update!(status: :running, started_at: Time.current)
    end
    ArenaCloseJob.set(wait_until: ends_at + CLOSE_AFTER).perform_later(id)
    pair!
  end

  # Free courts get the longest-waiting player and the closest rating among
  # the others waiting. Returns the games it started.
  def pair!
    started = transaction do
      lock!
      next [] unless pairing?

      free = (1..courts_count).to_a - games.status_playing.pluck(:court_number)
      queue = players.joins(:user).merge(User.active).where(paused: false).where.not(waiting_since: nil)
                     .order(:waiting_since, :id).to_a
      mu = Rating.where(sport: sport, user_id: queue.map(&:user_id)).pluck(:user_id, :mu).to_h
      ids = queue.map(&:user_id)
      # Two people who blocked each other are never sent to one court.
      apart = Block.where(blocker_id: ids, blocked_id: ids).pluck(:blocker_id, :blocked_id).flat_map { |a, b| [ [ a, b ], [ b, a ] ] }.to_set
      free.filter_map do |court_number|
        next if queue.size < 2

        # The longest wait first — unless nobody waiting may play them.
        first = queue.find { |c| queue.any? { |p| p != c && !apart.include?([ c.user_id, p.user_id ]) } }
        next unless first

        queue.delete(first)
        others = queue.reject { |p| apart.include?([ first.user_id, p.user_id ]) }
        last_opponent = last_opponent_of(first.user_id)
        others = others.reject { |p| p.user_id == last_opponent }.presence || others
        level = mu.fetch(first.user_id, DEFAULT_MU)
        partner = others.min_by { |p| [ (mu.fetch(p.user_id, DEFAULT_MU) - level).abs, p.waiting_since ] }
        queue.delete(partner)

        Arena::Player.where(id: [ first.id, partner.id ]).update_all(waiting_since: nil, updated_at: Time.current)
        games.create!(court_number: court_number, player1_id: first.user_id, player2_id: partner.user_id)
      end
    end
    started.each { |game| tell_paired(game) }
    started
  end

  # The host's score for a game on court: final, rated, and the court goes to
  # the next two.
  def record!(game, raw_sets)
    sets = self.class.read_sets(raw_sets)
    raise ArgumentError, "not a score" unless sets

    won1 = sets.count { |a, b| a > b }
    won2 = sets.count { |a, b| b > a }
    raise ArgumentError, "no winner" if sets.empty? || won1 == won2

    match = transaction do
      lock!
      game.lock!
      raise NotNow, "not on court" unless game.status_playing?

      winner_id = won1 > won2 ? game.player1_id : game.player2_id
      now = Time.current
      challenge = Challenge.create!(challenger_id: game.player1_id, opponent_id: game.player2_id, sport: sport,
                                    status: :played, proposed_at: game.created_at, accepted_at: game.created_at,
                                    location: court&.label || location)
      created = Match.create!(challenge: challenge, sport: sport, player1_id: game.player1_id, player2_id: game.player2_id,
                              winner_id: winner_id, reporter_id: game.player1_id, played_at: now, reported_at: now,
                              confirmed_at: now, status: :confirmed, score_data: { "sets" => sets })
      game.update!(status: :finished, winner_id: winner_id, challenge: challenge, finished_at: now)
      score!(winner_id, won: true)
      score!(game.opponent_id(winner_id), won: false)
      created
    end
    RatingRecalculationJob.perform_later(match.id)
    pair!
    match
  end

  # Somebody did not come: the game counts for nobody, the one who is missing
  # goes on a break (so the next free court is not theirs again), and the one
  # who came goes back to the front of the queue. Without `absent_id` both go
  # back to the front.
  def cancel!(game, absent_id: nil)
    transaction do
      lock!
      game.lock!
      raise NotNow, "not on court" unless game.status_playing?
      raise ArgumentError, "not on this game" if absent_id && !game.involves?(absent_id)

      game.update!(status: :cancelled, finished_at: Time.current)
      present = [ game.player1_id, game.player2_id ] - [ absent_id ]
      players.where(user_id: present).update_all(waiting_since: game.created_at)
      players.where(user_id: absent_id).update_all(paused: true, waiting_since: nil) if absent_id
    end
    pair!
  end

  def standings
    players.includes(user: { photo_attachment: :blob }).to_a
           .sort_by { |p| [ -p.points, -p.wins, p.losses, p.user.full_name.to_s ] }
  end

  # Games still on court lapse; places are fixed; everyone hears theirs.
  def finish!(force: false)
    finished = transaction do
      lock!
      next false if status_finished?
      next false unless force || Time.current >= ends_at + CLOSE_AFTER

      # Never started: called off, nobody placed, nobody told.
      if status_scheduled?
        players.update_all(waiting_since: nil)
        update!(status: :finished, finished_at: Time.current)
        next :called_off
      end

      games.status_playing.update_all(status: Arena::Game.statuses[:cancelled], finished_at: Time.current)
      players.update_all(waiting_since: nil)
      standings.each_with_index { |p, i| p.update_columns(final_place: i + 1) }
      update!(status: :finished, finished_at: Time.current)
      true
    end
    return false unless finished
    return true if finished == :called_off

    total = players.count
    players.includes(:user).find_each do |p|
      Notification.create_safely(p.user, :arena_finished, {
        arena_id: id, arena_name: name, place: p.final_place, players: total, points: p.points
      })
    end
    true
  end

  private

  def playing?(user) = games.status_playing.where("player1_id = :id OR player2_id = :id", id: user.id).exists?

  def last_opponent_of(user_id)
    last = games.where.not(status: :playing).where("player1_id = :id OR player2_id = :id", id: user_id).order(:created_at).last
    last&.opponent_id(user_id)
  end

  def score!(user_id, won:)
    player = players.find_by!(user_id: user_id)
    points = won ? (player.on_fire? ? WIN_ON_FIRE : WIN) : LOSS
    player.update!(
      points: player.points + points,
      wins: player.wins + (won ? 1 : 0),
      losses: player.losses + (won ? 0 : 1),
      streak: won ? player.streak + 1 : 0,
      waiting_since: player.paused ? nil : Time.current
    )
  end

  def tell_paired(game)
    [ [ game.player1, game.player2 ], [ game.player2, game.player1 ] ].each do |me, them|
      Notification.create_safely(me, :arena_paired, {
        arena_id: id, arena_name: name, court: game.court_number, actor_full_name: them.full_name
      })
    end
  end

  def ends_after_it_starts
    return if starts_at.blank? || ends_at.blank?
    errors.add(:ends_at, :after_start) unless ends_at > starts_at
  end
end
