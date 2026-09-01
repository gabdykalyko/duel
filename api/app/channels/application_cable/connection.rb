module ApplicationCable
  # The socket carries the same JWT the REST calls do. A browser cannot set an
  # Authorization header on a WebSocket, so the token arrives as a query
  # parameter — `:token` is already in config.filter_parameters, so it stays
  # out of the logs.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
    end

    private

    def find_verified_user
      token = request.params[:token].presence ||
              request.headers["Authorization"].to_s.split(" ").last
      reject_unauthorized_connection if token.blank?

      # The same decoder Warden uses on every request: it checks the signature,
      # the scope and the denylist, so a logged-out token cannot open a socket
      # that outlives the session.
      Warden::JWTAuth::UserDecoder.new.call(token, :user, nil)
    rescue JWT::DecodeError, Warden::JWTAuth::Errors::RevokedToken,
           Warden::JWTAuth::Errors::NilUser, Warden::JWTAuth::Errors::WrongScope,
           Warden::JWTAuth::Errors::WrongAud
      reject_unauthorized_connection
    end
  end
end
