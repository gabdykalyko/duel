class MatchSerializer
  include Alba::Resource

  # challenge_id: clients used to pair a match to a challenge by its two players,
  # which attaches a rematch to every earlier challenge between the same pair.
  # reporter_id: the reporter may not confirm or dispute their own result, so the
  # UI has to know who filed it.
  attributes :id, :status, :played_at, :reported_at, :confirmed_at, :score_data, :winner_id,
             :rating_outcome, :challenge_id, :reporter_id

  attribute :sport do |m|
    SportSerializer.new(m.sport).serializable_hash
  end

  attribute :player1 do |m|
    PublicUserSerializer.new(m.player1).serializable_hash
  end

  attribute :player2 do |m|
    PublicUserSerializer.new(m.player2).serializable_hash
  end

  attribute :void_at do |m|
    m.void_at if m.status_disputed?
  end

  # Whether the reporter still has their one correction left.
  attribute :correctable do |m|
    m.status_disputed? && m.corrected_at.nil?
  end

  attribute :auto_confirm_at do |m|
    m.auto_confirm_at if m.status_reported?
  end

  # Points each player gained or lost; nil while that player was provisional.
  attribute :rating_deltas do |m|
    { player1: m.rating_delta(:player1), player2: m.rating_delta(:player2) }
  end

  # The viewer's own answer to "would you play them again?" (nil before they
  # answer). Never the opponent's.
  attribute :my_feedback do |m|
    viewer = params[:viewer]
    next nil unless viewer

    m.feedbacks.find { |f| f.user_id == viewer.id }&.again
  end

  # Only meaningful alongside rating_outcome == "skipped_gap"; sent so clients
  # don't have to hardcode the threshold in three languages.
  attribute :rating_gap_cap do |_m|
    # On the scale players see: 400 points is 1.33.
    Ntrp.scale_delta(RatingRecalculator::RATING_GAP_CAP)
  end
end
