# A player who leaves the field — suspended by the operator or deleting their
# own account — must not leave anybody waiting on them. Their postings come
# down, every challenge still in play is called off, and the other side is told
# the way they would be had the player cancelled it themselves.
#
# Matches are left alone: a reported result is the opponent's as much as
# theirs, and it confirms or lapses on its own clock.
class OpenCommitments
  def self.release(user)
    new(user).release
  end

  def initialize(user)
    @user = user
    @name = user.full_name
  end

  def release
    take_postings_down
    call_off_challenges
    step_off_ladders
    leave_arenas
  end

  private

  def take_postings_down
    @user.open_games.status_open.find_each do |game|
      declined = game.withdraw!
      OpenGame.tell_closed(declined, @user) if declined.present?
    end
    # A filled posting is a game somebody is counting on; its challenge is
    # called off below, and the posting must not reopen for a player who is gone.
    @user.open_games.status_filled.update_all(status: OpenGame.statuses[:withdrawn])
  end

  # Nobody should be sent to a court to wait for somebody who is not coming.
  def leave_arenas
    Arena.where(id: Arena::Player.where(user: @user).select(:arena_id)).where.not(status: :finished).find_each { |arena| arena.withdraw!(@user) }
  end

  # Nobody should have to climb past a player who is not there.
  def step_off_ladders
    Ladder.where(id: Ladder::Rung.where(user: @user).select(:ladder_id)).find_each { |ladder| ladder.leave!(@user) }
  end

  def call_off_challenges
    Challenge.involving(@user).where(status: [ :pending, :accepted ]).find_each do |challenge|
      was_accepted = challenge.status_accepted?
      challenge.update!(status: :cancelled)

      # The responder who had taken somebody else's posting is gone: the slot
      # goes back up, as it does when a responder cancels.
      if was_accepted && challenge.challenger_id == @user.id
        challenge.open_game&.reopen!
      end

      Notification.create_safely(challenge.opponent_for(@user), :challenge_cancelled, {
        challenge_id:    challenge.id,
        actor_full_name: @name,
        sport_name:      challenge.sport.name(:en)
      })
    end
  end
end
