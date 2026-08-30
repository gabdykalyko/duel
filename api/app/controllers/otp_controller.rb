# Signing in and signing up are the same act: prove you hold the number.
#
# There is no password anywhere in the system, so this is the only way in. The
# token is issued by devise-jwt exactly as it was before — /otp/verify is a
# dispatch request, and signing the user in during it attaches the header.
class OtpController < ApplicationController
  before_action :authenticate_user!, only: :destroy

  # POST /otp/request
  def create
    return render_invalid_phone unless phone

    record, code = PhoneVerification.issue!(phone: phone, channel: channel, request_ip: request.remote_ip)
    OtpDelivery.deliver(phone: phone, code: code, channel: channel)

    render json: { sent: true, channel: channel, expires_at: record.expires_at }
  rescue PhoneVerification::TooManyRequests
    render json: { error: I18n.t("auth.too_many_codes", default: "Too many codes requested. Try again later.") },
           status: :too_many_requests
  end

  # POST /otp/verify
  def verify
    return render_invalid_phone unless phone

    verification = PhoneVerification.pending_for(phone)
    unless verification&.verify(params[:code])
      return render json: { error: I18n.t("auth.wrong_code", default: "That code is wrong or has expired") },
                    status: :unauthorized
    end

    user = User.find_by(phone: phone)
    created = user.nil?
    user ||= User.create!(phone: phone, locale: I18n.locale.to_s)
    user.update!(phone_verified_at: Time.current)

    sign_in(user, store: false)
    render json: {
      user: UserSerializer.new(user).serializable_hash,
      # A brand new account has nothing on it yet; the client sends them
      # straight into onboarding, which is where the name is collected.
      new_user: created
    }, status: created ? :created : :ok
  end

  # DELETE /logout — warden-jwt_auth has already denylisted the token by now.
  def destroy
    render json: { message: I18n.t("auth.logged_out", default: "Logged out") }
  end

  private

  def phone
    @phone ||= PhoneNumber.normalize(params[:phone])
  end

  def channel
    @channel ||= PhoneVerification.channels.key?(params[:channel].to_s) ? params[:channel].to_s : "sms"
  end

  def render_invalid_phone
    render json: { error: I18n.t("auth.invalid_phone", default: "That is not a Kazakh mobile number") },
           status: :unprocessable_entity
  end
end
