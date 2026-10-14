# The terms of use and the privacy policy (config/legal.yml): one text for
# both clients, and the version a player has to have accepted.
#
# Who the operator is and where to write come from LEGAL_OPERATOR and
# LEGAL_EMAIL, so nobody's name is committed; until they are set the text says
# plainly that they are missing.
module Legal
  SOURCE = YAML.safe_load_file(Rails.root.join("config/legal.yml")).freeze
  VERSION = SOURCE.fetch("version")
  DOCUMENTS = SOURCE.fetch("documents").keys.freeze

  PLACEHOLDERS = {
    "ru" => { operator: "[оператор не указан]", email: "[email не указан]" },
    "kk" => { operator: "[оператор көрсетілмеген]", email: "[email көрсетілмеген]" },
    "en" => { operator: "[operator not set]", email: "[email not set]" }
  }.freeze

  def self.document(id, locale)
    doc = SOURCE.dig("documents", id) or return nil
    lang = doc.key?(locale.to_s) ? locale.to_s : "ru"
    text = doc[lang]
    fill = {
      operator: ENV["LEGAL_OPERATOR"].presence || PLACEHOLDERS[lang][:operator],
      email:    ENV["LEGAL_EMAIL"].presence || PLACEHOLDERS[lang][:email]
    }
    {
      id: id, version: VERSION, title: text["title"],
      sections: text["sections"].map { |s| { heading: s["h"], paragraphs: s["p"].map { |p| format(p, **fill) } } }
    }
  end

  def self.current?(user) = user.terms_version == VERSION
end
