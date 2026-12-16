# The app registers its phone for push after every sign-in and launch, and
# takes it back before signing out (mobile/lib/push.ts). A token belongs to
# whoever signed in on that phone last — proven by the phone's secret, which
# the first registration hands out and the app keeps (PushDevice#claimable_with?).
class PushDevicesController < ApplicationController
  before_action :authenticate_user!

  # POST /push_devices { token, platform, locale, device_secret? }
  #
  # 200 { device_secret } — a new secret when this registration issued one
  # (the app keeps it), otherwise null. 409 when the token is another
  # account's and the secret does not match.
  def create
    device = PushDevice.find_or_initialize_by(token: params[:token].to_s)
    unless device.new_record? || device.user_id == current_user.id || device.claimable_with?(params[:device_secret])
      return render json: { error: I18n.t("errors.forbidden") }, status: :conflict
    end

    device.assign_attributes(user: current_user, platform: params[:platform], locale: locale_param, last_seen_at: Time.current)
    issued = device.issue_secret unless device.secret_digest
    if device.save
      render json: { device_secret: issued }
    else
      render json: { errors: device.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # DELETE /push_devices { token } — only one of the player's own.
  def destroy
    current_user.push_devices.where(token: params[:token].to_s).delete_all
    head :no_content
  end

  private

  def locale_param
    params[:locale].presence_in(User::AVAILABLE_LOCALES) || current_user.locale.presence || "ru"
  end
end
