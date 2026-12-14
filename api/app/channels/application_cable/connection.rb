module ApplicationCable
  # The socket carries the same credential the REST calls do. The phone app
  # sends its JWT; a WebSocket cannot carry an Authorization header, so the
  # token arrives as a query parameter — `:token` is already in
  # config.filter_parameters, so it stays out of the logs. The web build sends
  # nothing: its session cookie comes with the handshake, and warden reads the
  # user from it. allowed_request_origins keeps other sites from opening a
  # socket on a visitor's cookie.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
    end

    private

    def find_verified_user
      token = request.params[:token].presence ||
              request.headers["Authorization"].to_s.split(" ").last
      return session_user || reject_unauthorized_connection if token.blank?

      # The same decoder Warden uses on every request: it checks the signature,
      # the scope and the denylist, so a logged-out token cannot open a socket
      # that outlives the session.
      Warden::JWTAuth::UserDecoder.new.call(token, :user, nil)
    rescue JWT::DecodeError, Warden::JWTAuth::Errors::RevokedToken,
           Warden::JWTAuth::Errors::NilUser, Warden::JWTAuth::Errors::WrongScope,
           Warden::JWTAuth::Errors::WrongAud
      reject_unauthorized_connection
    end

    # Warden ran on the handshake (the socket is mounted inside the app), and
    # Devise's active_for_authentication? already turned a gone player away.
    def session_user
      env["warden"]&.user(:user)
    end
  end
end
