class ChallengeSerializer
  include Alba::Resource

  attributes :id, :status, :proposed_at, :scheduled_for, :location, :message, :open_game_id, :created_at, :rated,
             :accepted_at, :cancelled_by_id, :cancelled_late, :no_show_user_id

  # A league pairing: which season and division, so the card can say so.
  attribute :league do |challenge|
    division = challenge.league_division
    division && { season_id: division.season_id, season_name: division.season.name, division_name: division.name }
  end

  # A ladder challenge: declining or letting it lapse gives the place up, so the
  # card has to say so.
  attribute :ladder do |challenge|
    challenge.ladder && { id: challenge.ladder.id, name: challenge.ladder.name }
  end

  # Who said "I'll be there". Keyed by role, so each client reads its own side
  # and the other's without the serializer knowing who is asking.
  attribute :confirmed do |challenge|
    { challenger: challenge.challenger_confirmed_at.present?, opponent: challenge.opponent_confirmed_at.present? }
  end

  # Until when the player who came can record that the other did not.
  attribute :no_show_until do |challenge|
    challenge.scheduled_for + Challenge::NO_SHOW_WINDOW if challenge.status_accepted? && challenge.scheduled_for
  end

  attribute :expires_at do |challenge|
    challenge.expires_at if challenge.status_pending?
  end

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
