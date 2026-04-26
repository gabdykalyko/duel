class BlocksController < ApplicationController
  before_action :authenticate_user!

  def index
    blocked = current_user.blocked_users
    render json: { blocked: blocked.map { |u| PublicUserSerializer.new(u).serializable_hash } }
  end

  def create
    target = User.find(params[:user_id] || params.dig(:block, :user_id))
    if target.id == current_user.id
      return render json: { error: I18n.t("errors.cant_block_self", default: "Can't block yourself") }, status: :unprocessable_entity
    end
    block = current_user.blocks_made.find_or_initialize_by(blocked_id: target.id)
    if block.persisted? || block.save
      render json: { blocked: PublicUserSerializer.new(target).serializable_hash }, status: :created
    else
      render json: { errors: block.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    block = current_user.blocks_made.find_by(blocked_id: params[:user_id])
    block&.destroy
    head :no_content
  end
end
