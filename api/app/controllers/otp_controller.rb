# Signing in and signing up are the same act: prove you hold the number.
#
# There is no password anywhere in the system, so this is the only way in. The
# token is issued by devise-jwt exactly as it was before — /otp/verify is a
# dispatch request, and signing the user in during it attaches the header.
class OtpController < ApplicationController
  before_action :authenticate_user!, only: :destroy

  # GET /otp/channels — what this deployment can actually send over.
  def channels_index
    render json: { channels: OtpDelivery.available_channels }
  end

  # POST /otp/request
  def create
    return render_invalid_phone unless phone
    return render_unavailable_channel if requested_channel && !OtpDelivery.available_channels.include?(requested_channel)

    record, code = PhoneVerification.issue!(phone: phone, channel: channel, request_ip: request.remote_ip)

    begin
      OtpDelivery.deliver(phone: phone, code: code, channel: channel)
    rescue OtpDelivery::DeliveryFailed => e
      # A code was issued and nobody got it. Take the attempt back: the
      # per-number ceiling is there to stop somebody burning our money, not to
      # punish a person for a gateway that would not answer. Without this, a
      # number that Telegram cannot reach used up all five tries and then
      # started answering "too many codes" to somebody who never got one.
      record.destroy
      Rails.logger.error("[OTP] #{channel} -> #{PhoneNumber.masked(phone)} failed: #{e.message}")
      return render_delivery_failed
    end

    render json: { sent: true, channel: channel, expires_at: record.expires_at }
  rescue PhoneVerification::TooManyRequests
    render json: { error: I18n.t("auth.too_many_codes", default: "Too many codes requested. Try again later.") },
           status: :too_many_requests
  rescue PhoneVerification::TooSoon => e
    response.set_header("Retry-After", e.seconds.to_s)
    render json: { error: I18n.t("auth.wait_before_resend", seconds: e.seconds), retry_after: e.seconds },
           status: :too_many_requests
  rescue PhoneVerification::DailyCapReached
    Rails.logger.error("[OTP] daily cap of #{PhoneVerification.daily_cap} codes reached — sending paused; check for SMS pumping")
    render json: { error: I18n.t("auth.codes_paused") }, status: :service_unavailable
  end

  # POST /otp/verify
  def verify
    return render_invalid_phone unless phone
    # Consent is asked of everybody at every sign-in, before the code is
    # spent — asking only new numbers would tell anyone which numbers have an
    # account.
    unless ActiveModel::Type::Boolean.new.cast(params[:accept_terms])
      return render json: { error: I18n.t("auth.terms_required") }, status: :unprocessable_entity
    end

    verification = PhoneVerification.pending_for(phone)
    unless verification&.verify(params[:code])
      return render json: { error: I18n.t("auth.wrong_code", default: "That code is wrong or has expired") },
                    status: :unauthorized
    end

    user = User.find_by(phone: phone)
    # Only someone who just proved they hold the number learns it is suspended.
    if user&.suspended?
      return render json: { error: I18n.t("auth.suspended") }, status: :forbidden
    end

    created = user.nil?
    user ||= User.create!(phone: phone, locale: I18n.locale.to_s)
    user.update!(phone_verified_at: Time.current, **accepted_terms(user))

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

  def accepted_terms(user)
    Legal.current?(user) ? {} : { terms_accepted_at: Time.current, terms_version: Legal::VERSION }
  end

  def phone
    @phone ||= PhoneNumber.normalize(params[:phone])
  end

  # Nil when the caller expressed no preference — which is the only case where
  # choosing one for them is honest.
  def requested_channel
    @requested_channel ||= params[:channel].to_s.presence
  end

  def channel
    @channel ||= begin
      available = OtpDelivery.available_channels
      requested_channel && available.include?(requested_channel) ? requested_channel : available.first
    end
  end

  # The gateway reaches only numbers that hold an account on it, and that is by
  # far the likeliest reason a send fails, so the answer says so instead of
  # leaving somebody staring at an empty code field.
  def render_delivery_failed
    render json: {
      error: I18n.t("auth.delivery_failed", channel: I18n.t("auth.channels.#{channel}", default: channel)),
      channels: OtpDelivery.available_channels
    }, status: :bad_gateway
  end

  def render_unavailable_channel
    render json: {
      error: I18n.t("auth.channel_unavailable", default: "That way of sending the code is not available"),
      channels: OtpDelivery.available_channels
    }, status: :unprocessable_entity
  end

  def render_invalid_phone
    render json: { error: I18n.t("auth.invalid_phone", default: "That is not a Kazakh mobile number") },
           status: :unprocessable_entity
  end
end
