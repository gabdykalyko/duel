require "rails_helper"

RSpec.describe "What's new", type: :request do
  it "lists entries newest first, in the reader's language, without an account" do
    get "/changelog", headers: { "Accept-Language" => "kk" }, as: :json

    expect(response).to have_http_status(:ok)
    ids = json["entries"].map { |e| e["id"] }
    expect(ids).to eq ids.sort.reverse
    newest = YAML.safe_load_file(Rails.root.join("config/changelog.yml"), permitted_classes: [ Date ]).max_by { |e| e["id"] }
    expect(json["entries"].first["title"]).to eq newest.dig("kk", "title")
  end

  it "has every entry in ru, kk and en, with unique ids" do
    entries = YAML.safe_load_file(Rails.root.join("config/changelog.yml"), permitted_classes: [ Date ])

    expect(entries.map { |e| e["id"] }.uniq.size).to eq entries.size
    entries.each do |e|
      %w[ru kk en].each { |l| expect(e.dig(l, "title")).to be_present, "#{e['id']} lacks #{l}" }
    end
  end
end
