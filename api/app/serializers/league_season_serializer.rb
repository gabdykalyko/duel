# Pass the viewer: `LeagueSeasonSerializer.new(season, params: { viewer: current_user })`.
# Tables ride along once the season is on; before that, how many have signed
# up is the whole story.
class LeagueSeasonSerializer
  include Alba::Resource

  attributes :id, :name, :city, :starts_at, :ends_at, :status, :division_size

  attribute :closes_at do |season|
    season.closes_at
  end

  attribute :entries_count do |season|
    season.entries.size
  end

  attribute :my_entry do |season|
    entry = season.entries.find { |e| e.user_id == params[:viewer]&.id }
    entry && { division_id: entry.division_id, final_place: entry.final_place }
  end

  attribute :divisions do |season|
    next [] if season.status_registration?

    season.divisions.map do |division|
      {
        id:   division.id,
        name: division.name,
        standings: League::Standings.new(division).rows.each_with_index.map do |row, i|
          {
            place:      i + 1,
            user:       PublicUserSerializer.new(row.user).serializable_hash,
            played:     row.played,
            wins:       row.wins,
            losses:     row.losses,
            sets_won:   row.sets_won,
            sets_lost:  row.sets_lost,
            games_won:  row.games_won,
            games_lost: row.games_lost,
            points:     row.points
          }
        end
      }
    end
  end
end
