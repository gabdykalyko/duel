# A player asked for something the rules do not let them do: not theirs to do
# (:forbidden) or not now (:invalid_state). The models raise it, so the API
# (403 / 422) and the site (a redirect back with the message) refuse alike.
class ActionRefused < StandardError
  attr_reader :key

  def initialize(key)
    @key = key
    super(key.to_s)
  end

  def forbidden?
    key == :forbidden
  end

  def message_for_people
    I18n.t("errors.#{key}", default: key == :forbidden ? "Forbidden" : "Invalid state for this action")
  end
end
