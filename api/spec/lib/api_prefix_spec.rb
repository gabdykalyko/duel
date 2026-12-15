require "rails_helper"

RSpec.describe ApiPrefix do
  let(:seen) { [] }
  let(:app) do
    described_class.new(lambda do |env|
      seen << [ env["PATH_INFO"], env[ApiPrefix::ENV_KEY] ]
      [ 200, {}, [ "" ] ]
    end)
  end

  def get(path) = app.call(Rack::MockRequest.env_for(path))

  it "hands /api/... to the API without the prefix, marked" do
    get("/api/players/12?near=1")
    get("/api")
    expect(seen).to eq([ [ "/players/12", true ], [ "/", true ] ])
  end

  it "leaves every other path alone and unmarked, the site's pages included" do
    %w[/players/12 /apis /i/abc /login].each { |path| get(path) }
    expect(seen).to eq([ [ "/players/12", nil ], [ "/apis", nil ], [ "/i/abc", nil ], [ "/login", nil ] ])
  end
end
