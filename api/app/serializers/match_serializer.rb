class MatchSerializer
  include Alba::Resource

  attributes :id, :status, :played_at, :reported_at, :confirmed_at, :score_data, :winner_id,
             :rating_outcome

  attribute :sport do |m|
    SportSerializer.new(m.sport).serializable_hash
  end

  attribute :player1 do |m|
    PublicUserSerializer.new(m.player1).serializable_hash
  end

  attribute :player2 do |m|
    PublicUserSerializer.new(m.player2).serializable_hash
  end

  attribute :auto_confirm_at do |m|
    m.auto_confirm_at if m.status_reported?
  end

  # Only meaningful alongside rating_outcome == "skipped_gap"; sent so clients
  # don't have to hardcode the threshold in three languages.
  attribute :rating_gap_cap do |_m|
    RatingRecalculator::RATING_GAP_CAP
  end
end
