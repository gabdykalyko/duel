# The Avo admin has no HTML login of its own, so HTTP basic auth is the only
# gate in front of every record in the database. `admin` / `admin` is a
# convenience for dev and test; anywhere else, missing credentials must lock the
# door rather than open it — a deploy that forgets AVO_USERNAME should fail
# closed.
module AdminCredentials
  DEVELOPMENT_DEFAULT = "admin"

  module_function

  def configured?
    username.present? && password.present?
  end

  def username
    ENV["AVO_USERNAME"].presence || development_default
  end

  def password
    ENV["AVO_PASSWORD"].presence || development_default
  end

  # A request to Avo that names a user and password, and not the right ones
  # (Rack::Attack counts these). No credentials at all is not a wrong guess:
  # it is how a browser asks for the password prompt.
  def wrong?(env)
    return false unless configured?

    auth = Rack::Auth::Basic::Request.new(env)
    return false unless auth.provided? && auth.basic?

    given_user, given_password = auth.credentials
    !(ActiveSupport::SecurityUtils.secure_compare(given_user.to_s, username) &
      ActiveSupport::SecurityUtils.secure_compare(given_password.to_s, password))
  end

  def development_default
    DEVELOPMENT_DEFAULT if Rails.env.local?
  end
end
