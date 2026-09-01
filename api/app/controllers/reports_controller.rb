class ReportsController < ApplicationController
  before_action :authenticate_user!

  # Only your own. A report is between the reporter and the operator; the
  # person named in it is never told, and cannot count how many they have.
  def index
    reports = current_user.reports_made.includes(:reported).order(created_at: :desc)
    render json: { reports: reports.map { |r| ReportSerializer.new(r).serializable_hash } }
  end

  def create
    target = User.find_by(id: field(:user_id))
    return render json: { error: I18n.t("errors.report_target_missing") }, status: :not_found if target.nil?

    if target.id == current_user.id
      return render json: { error: I18n.t("errors.cant_report_self") }, status: :unprocessable_entity
    end

    unless Report.reasons.key?(field(:reason).to_s)
      return render json: { error: I18n.t("errors.report_reason_unknown") }, status: :unprocessable_entity
    end

    report = current_user.reports_made.build(
      reported: target,
      reason:   field(:reason),
      details:  field(:details).presence
    )

    unless report.save
      return render json: { errors: report.errors.full_messages }, status: :unprocessable_entity
    end

    # Reporting and blocking answer different questions — "make this stop" and
    # "somebody should know" — and most people who ask the second also want the
    # first. The client offers it as one checkbox rather than two trips.
    blocked = false
    if ActiveModel::Type::Boolean.new.cast(field(:block))
      current_user.blocks_made.find_or_create_by(blocked_id: target.id)
      blocked = true
    end

    notify_operators(report)

    render json: {
      report:  ReportSerializer.new(report).serializable_hash,
      blocked: blocked
    }, status: :created
  end

  private

  # Rails wraps a JSON body into params[:report], but only the keys that are
  # Report attributes — `user_id` and `block` are neither, so they arrive at
  # the top level. Read both, like BlocksController does.
  def field(name)
    value = params[name]
    value.nil? ? params.dig(:report, name) : value
  end

  # The operator is a player too, with the same app on their phone. A row in a
  # table nobody opens is not a safety feature.
  def notify_operators(report)
    User.admins.where.not(id: report.reporter_id).find_each do |admin|
      Notification.create_safely(admin, :report_filed, {
        report_id:       report.id,
        reason:          report.reason,
        reported_id:     report.reported_id,
        actor_full_name: report.reporter.full_name || report.reporter.short_name,
        reported_name:   report.reported.full_name || report.reported.short_name
      })
    end
  end
end
