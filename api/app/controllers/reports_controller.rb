class ReportsController < ApplicationController
  before_action :authenticate_user!

  # Only your own. A report is between the reporter and the operator; the
  # person named in it is never told, and cannot count how many they have.
  def index
    reports = current_user.reports_made.includes(:reported).order(created_at: :desc)
    render json: { reports: reports.map { |r| ReportSerializer.new(r).serializable_hash } }
  end

  # Report.file, shared with the site.
  def create
    target = User.find_by(id: field(:user_id))
    return render json: { error: I18n.t("errors.report_target_missing") }, status: :not_found if target.nil?

    block = ActiveModel::Type::Boolean.new.cast(field(:block)) || false
    report = Report.file(current_user, target, reason: field(:reason), details: field(:details), block: block)
    return render json: { errors: report.errors.full_messages }, status: :unprocessable_entity unless report.persisted?

    render json: { report: ReportSerializer.new(report).serializable_hash, blocked: block }, status: :created
  rescue ActionRefused => e
    render json: { error: e.message_for_people }, status: e.status
  end

  private

  # Rails wraps a JSON body into params[:report], but only the keys that are
  # Report attributes — `user_id` and `block` are neither, so they arrive at
  # the top level. Read both, like BlocksController does.
  def field(name)
    value = params[name]
    value.nil? ? params.dig(:report, name) : value
  end
end
