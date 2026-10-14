# A player following a court — see CreateCourtFollows.
class CourtFollow < ApplicationRecord
  belongs_to :user
  belongs_to :court

  MAX_PER_USER = 10

  validates :court_id, uniqueness: { scope: :user_id }
  validate :not_too_many, on: :create

  private

  def not_too_many
    return unless user && CourtFollow.where(user_id: user_id).count >= MAX_PER_USER

    errors.add(:base, :too_many_courts, count: MAX_PER_USER)
  end
end
