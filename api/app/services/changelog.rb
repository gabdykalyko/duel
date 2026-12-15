# "What's new", config/changelog.yml, in the reader's language: one text for
# the app (GET /changelog) and the site (/whats-new). The newest first.
module Changelog
  ENTRIES = YAML.safe_load_file(Rails.root.join("config/changelog.yml"), permitted_classes: [ Date ]).freeze

  def self.for(locale)
    lang = locale.to_s
    ENTRIES.map do |e|
      text = e[lang] || e["ru"]
      { id: e["id"], date: e["date"], title: text["title"], body: text["body"] }
    end
  end
end
