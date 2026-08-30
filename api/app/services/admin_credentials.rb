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

  def development_default
    DEVELOPMENT_DEFAULT if Rails.env.local?
  end
end
