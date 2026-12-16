require "rails_helper"

# Avo needs a controller per resource. Without one the page is a NameError the
# first time an operator opens it — which is how the open-postings and league
# pages shipped. Every resource opens, list and record.
RSpec.describe "Avo", type: :request do
  let(:auth) { { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("admin", "admin") } }

  resources = Dir[Rails.root.join("app/avo/resources/*.rb")].map { |f| File.basename(f, ".rb") }

  it "closes to an address after ten wrong passwords, even for the right one" do
    wrong = { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("admin", "guess") }

    get "/avo", headers: auth
    expect(response.status).to be < 400

    11.times { get "/avo", headers: wrong }
    expect(response).to have_http_status(:forbidden)

    get "/avo", headers: auth
    expect(response).to have_http_status(:forbidden)
  end

  it "has a resource for every file, and nothing else to check" do
    expect(resources).to include("league_season", "open_game", "user")
  end

  resources.each do |name|
    it "opens #{name.pluralize}, the list and a record" do
      record = case name
      when "league_season"   then create(:league_season)
      when "league_division" then League::Division.create!(season: create(:league_season), name: "A", position: 0)
      when "league_entry"    then League::Entry.create!(season: create(:league_season), user: create(:user))
      when "ladder_rung"     then create(:ladder).join!(create(:user))
      when "arena_player"    then create(:arena).players.create!(user: create(:user))
      when "arena_game"      then create(:arena).games.create!(court_number: 1, player1: create(:user), player2: create(:user))
      when "jwt_denylist"    then nil
      else
                 factory = name.to_sym
                 FactoryBot.factories.registered?(factory) ? create(factory) : nil
      end

      get "/avo/resources/#{name.pluralize}", headers: auth
      expect(response).to have_http_status(:ok)

      next unless record

      get "/avo/resources/#{name.pluralize}/#{record.id}", headers: auth
      expect(response).to have_http_status(:ok)
    end
  end

  # The forms are POSTs with `_method`, which an API-only app does not
  # understand until Rack::MethodOverride is in the stack.
  # Avo 4 reports to avohq.io once a day in production; only its version, the
  # host and the app name, not counts of what is in our database.
  it "does not send our resource and model counts to avohq.io" do
    expect(Avo.configuration.send_metadata).to be false
  end

  it "saves an edited record and deletes one, the way the forms send them" do
    court = create(:court)
    post "/avo/resources/courts/#{court.id}", params: { _method: "patch", court: { coordinates: "43.2400, 76.8900" } }, headers: auth
    expect(response).to have_http_status(:redirect)
    expect(court.reload.coordinates).to eq "43.24, 76.89"

    gone = create(:court)
    post "/avo/resources/courts/#{gone.id}", params: { _method: "delete" }, headers: auth
    expect(Court.exists?(gone.id)).to be false
  end
end
