require "rails_helper"

# A mistyped or dead link used to open a blank page: there was no
# public/404.html or 500.html, and a taken-down share answered with no body.
RSpec.describe "Error pages", type: :request do
  # As production renders them, not with the debug page.
  around do |example|
    config = Rails.application.env_config
    was = config.slice("action_dispatch.show_exceptions", "action_dispatch.show_detailed_exceptions")
    config.merge!("action_dispatch.show_exceptions" => :all, "action_dispatch.show_detailed_exceptions" => false)
    example.run
    config.merge!(was)
  end

  it "says an unknown address was not found, with a way back, in three languages" do
    get "/no-such-page", headers: SiteHelpers::HTML

    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("Страница не найдена", "Бет табылмады", "Page not found", 'href="/"', 'href="/kk"')
  end

  it "shows the same page for a share link that is not there" do
    [ "/s/no-such-link", "/s/y/no-such-link" ].each do |path|
      get path, headers: SiteHelpers::HTML

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Страница не найдена")
    end
  end

  it "has a page for a failure on our side" do
    expect(Rails.public_path.join("500.html").read).to include("Что-то сломалось", "Бірдеңе бұзылды", 'href="/"')
  end
end
