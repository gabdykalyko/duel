class Block < ApplicationRecord
  belongs_to :blocker, class_name: "User"
  belongs_to :blocked, class_name: "User"

  validates :blocker_id, uniqueness: { scope: :blocked_id }
  validate :different_users

  private

  def different_users
    errors.add(:blocked, :must_differ_from_blocker) if blocker_id == blocked_id
  end
end
