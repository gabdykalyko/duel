# What a player tells the operator. Blocking already protects the person who
# uses it — it just does so silently, so nobody running the community learns
# that somebody keeps not turning up. A report is the other half: it changes
# nothing for the two players and everything for the operator.
class Report < ApplicationRecord
  belongs_to :reporter, class_name: "User"
  belongs_to :reported, class_name: "User"

  # Named after what actually goes wrong in a pickup tennis community, in the
  # order it goes wrong. Clients render these; the API only validates them.
  enum :reason, {
    no_show:      0,
    wrong_score:  1,
    harassment:   2,
    fake_profile: 3,
    spam:         4,
    other:        5
  }, prefix: true

  enum :status, { open: 0, reviewed: 1, dismissed: 2 }, prefix: true

  DETAILS_LIMIT = 1000

  # Mass-reporting a rival is the obvious way to abuse this. One open report
  # per pair is enforced by a unique index; this caps the other direction —
  # one person filing against half the leaderboard in an afternoon.
  DAILY_LIMIT = 10

  validates :details, length: { maximum: DETAILS_LIMIT }
  # "Other" with nothing written is a complaint the operator cannot act on.
  validates :details, presence: true, if: :reason_other?

  validate :different_users
  validate :not_already_open, on: :create
  validate :within_daily_limit, on: :create

  # A report from the API (POST /reports) or a player's card on the site:
  # saved, the operators told, and the reported player blocked too when the
  # reporter asks (`block`). Returned unsaved with its errors; refused for
  # oneself and for a reason that does not exist.
  def self.file(reporter, target, reason:, details: nil, block: false)
    raise ActionRefused, :cant_report_self if target.id == reporter.id
    raise ActionRefused, :report_reason_unknown unless reasons.key?(reason.to_s)

    report = reporter.reports_made.build(reported: target, reason: reason, details: details.presence)
    return report unless report.save

    # Reporting and blocking answer different questions — "make this stop" and
    # "somebody should know" — and most people who ask the second also want
    # the first. Clients offer it as one checkbox rather than two trips.
    reporter.block!(target) if block
    report.tell_operators
    report
  end

  # The operator is a player too, with the same app on their phone. A row in
  # a table nobody opens is not a safety feature.
  def tell_operators
    User.admins.where.not(id: reporter_id).find_each do |admin|
      Notification.create_safely(admin, :report_filed, {
        report_id:       id,
        reason:          reason,
        reported_id:     reported_id,
        actor_full_name: reporter.full_name || reporter.short_name,
        reported_name:   reported.full_name || reported.short_name
      })
    end
  end

  scope :open_first, -> { order(Arel.sql("reports.status = 0 DESC"), created_at: :desc) }

  # So the operator never has to remember to fill it in.
  before_save :stamp_reviewed_at, if: -> { status_changed? && !status_open? }

  private

  def stamp_reviewed_at
    self.reviewed_at ||= Time.current
  end

  def different_users
    errors.add(:reported, :must_differ_from_reporter) if reporter_id == reported_id
  end

  def not_already_open
    return if reporter_id.blank? || reported_id.blank?
    return unless Report.status_open.exists?(reporter_id: reporter_id, reported_id: reported_id)
    errors.add(:base, :report_already_open)
  end

  def within_daily_limit
    return if reporter_id.blank?
    return if Report.where(reporter_id: reporter_id).where(created_at: 24.hours.ago..).count < DAILY_LIMIT
    errors.add(:base, :too_many_reports)
  end
end
