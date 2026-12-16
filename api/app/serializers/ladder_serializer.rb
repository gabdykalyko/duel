# Pass the viewer and their hidden ids:
# `LadderSerializer.new(ladder, params: { viewer:, hidden: })`. Players the
# viewer blocked or was blocked by are left out, as everywhere; positions keep
# their real numbers, so a gap is all that shows.
class LadderSerializer
  include Alba::Resource

  attributes :id, :name, :city, :reach

  attribute :sport do |ladder|
    SportSerializer.new(ladder.sport).serializable_hash
  end

  attribute :players_count do |ladder|
    ladder.rungs.size
  end

  attribute :me do |ladder|
    rung = ladder.rungs.find { |r| r.user_id == params[:viewer].id }
    next nil unless rung

    open = ladder.open_challenges.involving(params[:viewer]).order(:id).last
    { position: rung.position, away_until: rung.away? ? rung.away_until : nil, open_challenge_id: open&.id }
  end

  attribute :rungs do |ladder|
    viewer = params[:viewer]
    busy   = ladder.busy_user_ids
    mine   = ladder.rungs.find { |r| r.user_id == viewer.id }
    shown  = ladder.rungs.reject { |r| params[:hidden].include?(r.user_id) }
    # The reach passes over who blocked the viewer and who is gone, not whom
    # the viewer blocked (Ladder#reachable?, User#ladder_passed_ids).
    passed = params[:passed] || viewer.ladder_passed_ids
    skip   = ladder.rungs.select { |r| passed.include?(r.user_id) }.map(&:position)
    ratings = Rating.where(sport_id: ladder.sport_id, user_id: shown.map(&:user_id)).index_by(&:user_id)

    shown.map do |rung|
      rating = ratings[rung.user_id]
      {
        position:      rung.position,
        user:          PublicUserSerializer.new(rung.user).serializable_hash,
        score:         rating&.public_score,
        provisional:   rating.nil? || rating.provisional?,
        away_until:    rung.away? ? rung.away_until : nil,
        busy:          busy.include?(rung.user_id),
        can_challenge: !!(mine && ladder.active? && ladder.reachable?(mine.position, rung.position, skip: skip) &&
                          !rung.away? && !busy.include?(rung.user_id) && !busy.include?(viewer.id))
      }
    end
  end
end
