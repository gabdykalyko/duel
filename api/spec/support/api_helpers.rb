# Signs in over the real Devise endpoint so request specs exercise the same JWT
# path clients do, rather than stubbing warden.
module ApiHelpers
  def auth_headers_for(user)
    come_back_later(user.phone)
    post "/otp/request", params: { phone: user.phone }, as: :json
    raise "code request failed: #{response.status} #{response.body}" unless response.successful?

    code = otp_mailbox.last_code_for(user.phone)
    post "/otp/verify", params: { phone: user.phone, code: code, accept_terms: true }, as: :json
    raise "login failed: #{response.status} #{response.body}" unless response.successful?
    token = response.headers["Authorization"]

    # Devise needs session middleware in this API (see config/application.rb),
    # so a login also leaves a cookie. Integration tests keep the jar between
    # requests, which would let the first user logged in win over every later
    # Authorization header. Drop it and let the JWT be the only credential.
    reset!

    { "Authorization" => token }
  end

  # A second sign-in for the same number inside an example would otherwise
  # meet the resend wait (PhoneVerification::RESEND_WAITS); the earlier codes
  # are moved out of the window, as if the person had come back later.
  def come_back_later(phone)
    PhoneVerification.where(phone: phone)
                     .update_all(created_at: PhoneVerification::PER_PHONE_WINDOW.ago - 1.minute)
  end

  def json
    JSON.parse(response.body)
  end

  # Whatever the app "sent" during this example.
  def otp_mailbox
    OtpDelivery.adapter
  end

  # Guards the leaderboard and inbox against regressing into a query per row.
  def count_queries
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].to_s.match?(/SCHEMA|TRANSACTION/) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end
end
