# The app registers its phone for push after every sign-in and launch, and
# takes it back before signing out (mobile/lib/push.ts). A token belongs to
# whoever signed in on that phone last.
class PushDevicesController < ApplicationController
  before_action :authenticate_user!

  # POST /push_devices { token, platform, locale }
  def create
    device = PushDevice.find_or_initialize_by(token: params[:token].to_s)
    device.assign_attributes(user: current_user, platform: params[:platform], locale: locale_param, last_seen_at: Time.current)
    if device.save
      head :no_content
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
