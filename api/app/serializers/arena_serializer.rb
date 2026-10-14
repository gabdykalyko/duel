# Pass the viewer: `ArenaSerializer.new(arena, params: { viewer:, detail:, hidden: })`.
# The list carries the summary; `detail` adds the live table, the courts and
# the last results. Players the viewer blocked or was blocked by are left out
# of the table, as everywhere; places keep their real numbers.
class ArenaSerializer
  include Alba::Resource

  attributes :id, :name, :city, :location, :starts_at, :ends_at, :status, :courts_count

  attribute :host do |arena|
    PublicUserSerializer.new(arena.host).serializable_hash
  end

  attribute :is_host do |arena|
    arena.hosted_by?(params[:viewer])
  end

  attribute :players_count do |arena|
    arena.players.size
  end

  attribute :me do |arena|
    player = arena.players.find { |p| p.user_id == params[:viewer].id }
    next nil unless player

    game = arena.games.status_playing.find_by("player1_id = :id OR player2_id = :id", id: player.user_id) if params[:detail]
    {
      state: player.state, points: player.points, wins: player.wins, losses: player.losses,
      on_fire: player.on_fire?, final_place: player.final_place,
      court: game&.court_number,
      opponent: game && PublicUserSerializer.new(User.find(game.opponent_id(player.user_id))).serializable_hash
    }
  end

  attribute :standings do |arena|
    next nil unless params[:detail]

    hidden = params[:hidden] || []
    arena.standings.each_with_index.filter_map do |p, i|
      next if hidden.include?(p.user_id)

      { place: i + 1, user: PublicUserSerializer.new(p.user).serializable_hash, points: p.points,
        wins: p.wins, losses: p.losses, on_fire: p.on_fire?, state: p.state }
    end
  end

  attribute :courts do |arena|
    next nil unless params[:detail]

    games = arena.games.status_playing.includes(:player1, :player2).index_by(&:court_number)
    (1..arena.courts_count).map do |n|
      game = games[n]
      # A court with somebody the viewer blocked on it is only "taken" —
      # except to the host, who has to enter its score.
      shown = game && (arena.hosted_by?(params[:viewer]) || !hides?(game))
      { number: n, taken: !game.nil?, game: shown ? game_json(game) : nil }
    end
  end

  attribute :recent do |arena|
    next nil unless params[:detail]

    arena.games.status_finished.includes(:player1, :player2, challenge: :match).order(finished_at: :desc).limit(10)
         .reject { |g| hides?(g) }.map { |g| game_json(g) }
  end

  helper do
    def hides?(game)
      hidden = params[:hidden] || []
      hidden.include?(game.player1_id) || hidden.include?(game.player2_id)
    end

    def game_json(game)
      {
        id: game.id, court: game.court_number, started_at: game.created_at, winner_id: game.winner_id,
        player1: PublicUserSerializer.new(game.player1).serializable_hash,
        player2: PublicUserSerializer.new(game.player2).serializable_hash,
        sets: game.challenge&.match&.sets
      }
    end
  end
end
