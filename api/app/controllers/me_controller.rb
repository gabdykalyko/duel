class MeController < ApplicationController
  before_action :authenticate_user!

  def show
    render json: { user: UserSerializer.new(current_user).serializable_hash }
  end

  def update
    if current_user.update(me_params)
      render json: { user: UserSerializer.new(current_user).serializable_hash }
    else
      render json: { errors: current_user.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private

  def me_params
    params.require(:user).permit(
      :first_name, :last_name, :locale, :city, :district,
      :gender, :dob, :bio, :phone
    )
  end
end
