class BlocksController < ApplicationController
  before_action :authenticate_user!

  def index
    blocked = current_user.blocked_users
    render json: { blocked: blocked.map { |u| PublicUserSerializer.new(u).serializable_hash } }
  end

  # User#block! and #unblock!, shared with the site.
  def create
    target = User.find(params[:user_id] || params.dig(:block, :user_id))
    current_user.block!(target)
    render json: { blocked: PublicUserSerializer.new(target).serializable_hash }, status: :created
  rescue ActionRefused => e
    render json: { error: e.message_for_people }, status: e.status
  end

  def destroy
    current_user.unblock!(params[:user_id])
    head :no_content
  end
end
