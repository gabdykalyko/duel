module Site
  # FAQ and "What's new": the same texts as the app's screens (Faq, Changelog).
  class InfoController < SiteController
    # GET /faq
    def faq
      @section = :faq
      @questions = Faq.for(I18n.locale)
    end

    # GET /whats-new
    def whats_new
      @section = :whats_new
      @entries = Changelog.for(I18n.locale)
    end
  end
end
