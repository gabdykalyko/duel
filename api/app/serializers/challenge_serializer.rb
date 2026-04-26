class ChallengeSerializer
  include Alba::Resource

  attributes :id, :status, :proposed_at, :scheduled_for, :message, :created_at

  attribute :sport do |challenge|
    SportSerializer.new(challenge.sport).serializable_hash
  end

  attribute :challenger do |challenge|
    PublicUserSerializer.new(challenge.challenger).serializable_hash
  end

  attribute :opponent do |challenge|
    PublicUserSerializer.new(challenge.opponent).serializable_hash
  end
end
