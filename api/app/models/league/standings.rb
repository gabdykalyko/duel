# A division's table from its confirmed league matches: 3 points for a win, 1
# for a loss — turning up and playing is worth something (Ultimate Tennis
# rewards it the same way) — then set difference, game difference, wins.
module League
  class Standings
    WIN = 3
    LOSS = 1

    Row = Struct.new(:entry, :played, :wins, :losses, :sets_won, :sets_lost, :games_won, :games_lost, keyword_init: true) do
      def user = entry.user
      def points = wins * WIN + losses * LOSS
      def set_diff = sets_won - sets_lost
      def game_diff = games_won - games_lost
    end

    def initialize(division)
      @division = division
    end

    def rows
      entries = @division.entries.includes(user: { photo_attachment: :blob }).to_a
      table = entries.to_h do |e|
        [ e.user_id, Row.new(entry: e, played: 0, wins: 0, losses: 0, sets_won: 0, sets_lost: 0, games_won: 0, games_lost: 0) ]
      end

      matches.each do |m|
        [ [ m.player1_id, 0 ], [ m.player2_id, 1 ] ].each do |player_id, side|
          row = table[player_id] or next
          row.played += 1
          m.winner_id == player_id ? row.wins += 1 : row.losses += 1
          Array(m.sets).each do |set|
            mine, theirs = side.zero? ? set : set.reverse
            row.games_won += mine.to_i
            row.games_lost += theirs.to_i
            mine.to_i > theirs.to_i ? row.sets_won += 1 : row.sets_lost += 1
          end
        end
      end

      table.values.sort_by { |r| [ -r.points, -r.set_diff, -r.game_diff, -r.wins, r.user.full_name.to_s ] }
    end

    private

    def matches
      Match.status_confirmed.joins(:challenge).where(challenges: { league_division_id: @division.id })
    end
  end
end
