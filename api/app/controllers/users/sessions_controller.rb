class Users::SessionsController < Devise::SessionsController
  respond_to :json

  skip_before_action :verify_signed_out_user, only: :destroy

  def destroy
    # The JWT has already been added to the denylist by warden-jwt_auth's
    # revocation middleware before this action runs.
    render json: { message: I18n.t("auth.logged_out", default: "Logged out") }, status: :ok
  end

  private

  def respond_with(resource, _opts = {})
    render json: { user: UserSerializer.new(resource).serializable_hash }, status: :ok
  end
end
