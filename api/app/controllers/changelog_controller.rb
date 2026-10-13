# "What's new": config/changelog.yml in the reader's language. Public — there
# is nothing private in it, and the welcome page may link to it.
class ChangelogController < ApplicationController
  ENTRIES = YAML.safe_load_file(Rails.root.join("config/changelog.yml"), permitted_classes: [ Date ]).freeze

  def index
    lang = I18n.locale.to_s
    render json: {
      entries: ENTRIES.map do |e|
        text = e[lang] || e["ru"]
        { id: e["id"], date: e["date"], title: text["title"], body: text["body"] }
      end
    }
  end
end
