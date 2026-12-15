require "rails_helper"
require "tmpdir"

RSpec.describe WebClient do
  let(:root) { Dir.mktmpdir }
  let(:seen) { [] }
  let(:inner) do
    lambda do |env|
      seen << env["PATH_INFO"]
      [ 200, { "content-type" => "application/json" }, [ "{}" ] ]
    end
  end
  let(:app) { described_class.new(inner, root: root) }

  before do
    FileUtils.mkdir_p(File.join(root, "app/_expo/static/js/web"))
    File.write(File.join(root, "app/index.html"), "<!doctype html><title>Duel app</title>")
    File.write(File.join(root, "app/_expo/static/js/web/entry-abc123.js"), "1")
  end

  after { FileUtils.remove_entry(root) }

  def get(path, method: "GET")
    app.call(Rack::MockRequest.env_for(path, method: method))
  end

  it "is installed when the image put the app's web build in public/app" do
    expect(described_class.installable?(root)).to be true
    FileUtils.rm(File.join(root, "app/index.html"))
    expect(described_class.installable?(root)).to be false
  end

  it "redirects /app and every route under it to the same page of the site, never the build's index.html" do
    {
      "/app" => "/rating", "/app/" => "/rating", "/app/index.html" => "/rating",
      "/app/players/12" => "/players/12", "/app/chat/3?lng=kk" => "/chat/3?lng=kk", "/app/rating" => "/rating/how"
    }.each do |from, to|
      status, headers, = get(from)
      expect([ status, headers["location"] ]).to eq([ 301, to ]), from
    end
    expect(seen).to be_empty
  end

  it "lets the build's files through to the static server" do
    get("/app/_expo/static/js/web/entry-abc123.js")
    expect(seen).to eq([ "/app/_expo/static/js/web/entry-abc123.js" ])
  end

  it "leaves the public pages and the server's own paths to Rails" do
    paths = %w[/ /kk /kk/terms /i/abc /terms /privacy /up /cable /avo /avo/resources/users /avo-assets/avo.base.css
               /s/abc /s/abc/card.png /rails/active_storage/blobs/x /assets/avo.css /og/duel-ru.png]
    paths.each { |path| get(path) }
    expect(seen).to eq(paths)
  end

  it "redirects the old web client's addresses to the same page of the site, keeping the query" do
    {
      "/leaderboard" => "/rating", "/leaderboard?city=Almaty" => "/rating?city=Almaty",
      "/welcome" => "/onboarding", "/signup" => "/login", "/about" => "/", "/rules" => "/"
    }.each do |from, to|
      status, headers, = get(from)
      expect([ status, headers["location"] ]).to eq([ 301, to ]), from
    end
    expect(seen).to be_empty
  end

  it "leaves the site's own pages to Rails" do
    paths = %w[/login /kk/login /faq /whats-new /onboarding /rating /rating/how /ladders /league /players/12 /games /games/new /challenges /challenges/7 /arenas /arenas/4 /chat /chat/3 /notifications /me]
    paths.each { |path| get(path) }
    expect(seen).to eq(paths)
  end

  it "never redirects a call to the API or anything but a page request" do
    app.call(Rack::MockRequest.env_for("/players/12", ApiPrefix::ENV_KEY => true))
    get("/players", method: "POST")
    expect(seen).to eq(%w[/players/12 /players])
  end
end
