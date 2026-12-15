# Questions and answers (Faq, config/faq.yml) in the reader's language.
# Public, like "What's new" — it explains the app to people deciding whether to
# join. The site shows the same at /faq (Site::InfoController).
class FaqController < ApplicationController
  def index
    render json: { questions: Faq.for(I18n.locale) }
  end
end
