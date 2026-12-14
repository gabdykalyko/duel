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
    File.write(File.join(root, "index.html"), "<!doctype html><title>Duel</title>")
    File.write(File.join(root, "favicon.svg"), "<svg/>")
  end

  after { FileUtils.remove_entry(root) }

  def get(path, method: "GET")
    app.call(Rack::MockRequest.env_for(path, method: method))
  end

  it "hands /api/... to the API without the prefix, as the Vite proxy does" do
    status, = get("/api/players/12?near=1")
    expect(status).to eq(200)
    expect(seen).to eq([ "/players/12" ])
  end

  it "maps a bare /api to the API's root" do
    get("/api")
    expect(seen).to eq([ "/" ])
  end

  it "does not strip a path that only starts with the letters api" do
    status, headers, = get("/apis")
    expect(seen).to be_empty
    expect([ status, headers["content-type"] ]).to eq([ 200, "text/html; charset=utf-8" ])
  end

  it "answers a route of the web client with index.html, never cached" do
    status, headers, body = get("/players/12")
    expect(status).to eq(200)
    expect(headers["cache-control"]).to eq("no-cache")
    expect(body.join).to include("<title>Duel</title>")
    expect(seen).to be_empty
  end

  it "leaves the root and the other public pages to Rails" do
    %w[/ /kk /kk/terms /i/abc /terms /privacy].each { |path| get(path) }
    expect(seen).to eq(%w[/ /kk /kk/terms /i/abc /terms /privacy])
  end

  it "marks a request that came in through /api, so a public page never answers it" do
    marks = []
    app = described_class.new(->(env) { marks << env[WebClient::API_ENV_KEY]; [ 200, {}, [ "" ] ] }, root: root)
    app.call(Rack::MockRequest.env_for("/api/i/abc"))
    app.call(Rack::MockRequest.env_for("/i/abc"))
    expect(marks).to eq([ true, nil ])
  end

  it "leaves the server's own paths at the root" do
    %w[/up /cable /avo /avo/resources/users /avo-assets/avo.base.css /s/abc /s/abc/card.png /rails/active_storage/blobs/x /assets/avo.css].each do |path|
      get(path)
    end
    expect(seen).to eq(%w[/up /cable /avo /avo/resources/users /avo-assets/avo.base.css /s/abc /s/abc/card.png /rails/active_storage/blobs/x /assets/avo.css])
  end

  it "lets a file that exists in public/ through to the static server" do
    get("/favicon.svg")
    expect(seen).to eq([ "/favicon.svg" ])
  end

  describe "the app's web build under /app" do
    before do
      FileUtils.mkdir_p(File.join(root, "app/_expo/static/js/web"))
      File.write(File.join(root, "app/index.html"), "<!doctype html><title>Duel app</title>")
      File.write(File.join(root, "app/_expo/static/js/web/entry-abc123.js"), "1")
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

    it "never answers an /app path with the old web client" do
      FileUtils.rm(File.join(root, "app/index.html"))
      get("/app/players/12")
      expect(seen).to eq([ "/app/players/12" ])
    end

    it "is enough on its own to install the middleware" do
      FileUtils.rm(File.join(root, "index.html"))
      expect(described_class.installable?(root)).to be true

      _, _, body = get("/app/players/12")
      expect(body.join).to include("Duel app")
      get("/players/12") # no web/ build: the API (and later Rails pages) answer
      expect(seen).to eq([ "/players/12" ])
    end
  end

  it "does not answer a POST outside /api with the web client" do
    get("/players", method: "POST")
    expect(seen).to eq([ "/players" ])
  end
end
