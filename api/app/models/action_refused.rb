# A player asked for something the rules do not let them do: not theirs to do
# (:forbidden), not now (:invalid_state), or another errors.* key with the
# status the API answers it with. The models raise it, so the API and the
# site (a redirect back with the message) refuse alike.
class ActionRefused < StandardError
  attr_reader :key, :status

  def initialize(key, status: key == :forbidden ? :forbidden : :unprocessable_entity)
    @key = key
    @status = status
    super(key.to_s)
  end

  def forbidden? = status == :forbidden

  def message_for_people
    I18n.t("errors.#{key}", default: key == :forbidden ? "Forbidden" : "Invalid state for this action")
  end
end
