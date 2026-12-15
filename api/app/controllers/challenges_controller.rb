class ChallengesController < ApplicationController
  before_action :authenticate_user!
  include PerPlayerLimits
  limit_per_player :create, to: 20, within: 1.hour
  before_action :set_challenge, only: [ :show, :accept, :decline, :cancel, :attend, :no_show, :schedule ]

  def index
    challenges = current_user.challenges
    challenges = challenges.where(status: params[:status]) if params[:status].present?

    challenges = challenges.includes(:challenger, :opponent, :sport, :ladder, league_division: :season).order(created_at: :desc)
    render json: { challenges: challenges.map { |c| ChallengeSerializer.new(c).serializable_hash } }
  end

  def show
    render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
  end

  # The rules are Challenge.issue's, shared with the site.
  def create
    challenge = Challenge.issue(current_user, challenge_params)
    if challenge.persisted?
      render json: { challenge: ChallengeSerializer.new(challenge).serializable_hash }, status: :created
    else
      render json: { errors: challenge.errors.full_messages }, status: :unprocessable_entity
    end
  rescue Challenge::Blocked
    render json: { error: I18n.t("errors.challenge_blocked") }, status: :forbidden
  end

  # What either player does with it: the rules are Challenge's (#accept_by!
  # and the rest), shared with the site's «Игры».
  def accept
    act { @challenge.accept_by!(current_user) }
  end

  def decline
    act { @challenge.decline_by!(current_user) }
  end

  def cancel
    act { @challenge.cancel_by!(current_user) }
  end

  def schedule
    at = Time.zone.parse(params.dig(:challenge, :scheduled_for).to_s) rescue nil
    location = params[:challenge]&.key?(:location) ? params.dig(:challenge, :location) : :keep
    act { @challenge.schedule_by(current_user, at: at, location: location) }
  end

  def attend
    act { @challenge.attend_by!(current_user) }
  end

  def no_show
    act { @challenge.report_no_show_by!(current_user) }
  end

  private

  # The challenge as it now stands; its errors when the action returned false;
  # 403 or 422 when it was refused.
  def act
    if yield == false
      render json: { errors: @challenge.errors.full_messages }, status: :unprocessable_entity
    else
      render json: { challenge: ChallengeSerializer.new(@challenge).serializable_hash }
    end
  rescue ActionRefused => e
    render json: { error: e.message_for_people }, status: e.forbidden? ? :forbidden : :unprocessable_entity
  end

  def set_challenge
    @challenge = Challenge.involving(current_user).find(params[:id])
  end

  def challenge_params
    params.require(:challenge).permit(:opponent_id, :sport_id, :scheduled_for, :location, :message, :ladder_id, :rated)
  end
end
