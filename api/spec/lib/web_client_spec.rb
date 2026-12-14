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

  it "hands /api/... to the API without the prefix" do
    status, = get("/api/players/12?near=1")
    expect(status).to eq(200)
    expect(seen).to eq([ "/players/12" ])
  end

  it "maps a bare /api to the API's root" do
    get("/api")
    expect(seen).to eq([ "/" ])
  end

  it "marks a request that came in through /api, so a public page never answers it" do
    marks = []
    app = described_class.new(->(env) { marks << env[WebClient::API_ENV_KEY]; [ 200, {}, [ "" ] ] }, root: root)
    app.call(Rack::MockRequest.env_for("/api/i/abc"))
    app.call(Rack::MockRequest.env_for("/i/abc"))
    expect(marks).to eq([ true, nil ])
  end

  it "does not strip a path that only starts with the letters api" do
    get("/apis")
    expect(seen).to eq([ "/apis" ])
  end

  it "answers /app and every route under it with the app's index.html, never cached" do
    %w[/app /app/ /app/index.html /app/players/12 /app/chat/3].each do |path|
      status, headers, body = get(path)
      expect([ status, headers["cache-control"] ]).to eq([ 200, "no-cache" ]), path
      expect(body.join).to include("<title>Duel app</title>"), path
    end
    expect(seen).to be_empty
  end

  it "lets the app's bundles through to the static server and its long cache" do
    get("/app/_expo/static/js/web/entry-abc123.js")
    expect(seen).to eq([ "/app/_expo/static/js/web/entry-abc123.js" ])
  end

  it "leaves the public pages and the server's own paths to Rails" do
    paths = %w[/ /kk /kk/terms /i/abc /terms /privacy /up /cable /avo /avo/resources/users /avo-assets/avo.base.css
               /s/abc /s/abc/card.png /rails/active_storage/blobs/x /assets/avo.css /og/duel-ru.png]
    paths.each { |path| get(path) }
    expect(seen).to eq(paths)
  end

  it "redirects the old web client's addresses to the same screen in the app, keeping the query" do
    {
      "/leaderboard" => "/app/", "/players/12" => "/app/players/12", "/chat/3" => "/app/chat/3", "/chat" => "/app/chat",
      "/challenges" => "/app/challenges", "/welcome" => "/app/onboarding", "/signup" => "/app/login",
      "/arenas/4" => "/app/arenas/4", "/about" => "/", "/rules" => "/", "/games?tab=mine" => "/app/games?tab=mine"
    }.each do |from, to|
      status, headers, = get(from)
      expect([ status, headers["location"] ]).to eq([ 301, to ]), from
    end
    expect(seen).to be_empty
  end

  it "never redirects a call to the API or anything but a page request" do
    get("/api/players/12")
    get("/players", method: "POST")
    expect(seen).to eq(%w[/players/12 /players])
  end
end
