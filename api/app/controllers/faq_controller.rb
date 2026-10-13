# Questions and answers: config/faq.yml in the reader's language. Public, like
# "What's new" — it explains the app to people deciding whether to join.
class FaqController < ApplicationController
  ENTRIES = YAML.safe_load_file(Rails.root.join("config/faq.yml")).freeze

  def index
    lang = I18n.locale.to_s
    render json: {
      questions: ENTRIES.map do |e|
        text = e[lang] || e["ru"]
        { id: e["id"], question: text["q"], answer: text["a"] }
      end
    }
  end
end
