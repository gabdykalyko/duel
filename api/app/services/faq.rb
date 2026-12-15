# Questions and answers, config/faq.yml, in the reader's language: one text for
# the app (GET /faq) and the site (/faq).
module Faq
  ENTRIES = YAML.safe_load_file(Rails.root.join("config/faq.yml")).freeze

  def self.for(locale)
    lang = locale.to_s
    ENTRIES.map do |e|
      text = e[lang] || e["ru"]
      { id: e["id"], question: text["q"], answer: text["a"] }
    end
  end
end
