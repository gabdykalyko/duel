require "rails_helper"

RSpec.describe "Questions and answers", type: :request do
  it "answers in the requested language, without an account" do
    get "/faq?locale=kk"

    expect(response).to have_http_status(:ok)
    first = json["questions"].first
    expect(first["id"]).to eq "no_rating"
    expect(first["question"]).to include("Калибровка")
    expect(first["answer"]).to include("NTRP")
  end

  it "has every question and answer in ru, kk and en, with unique ids" do
    entries = YAML.safe_load_file(Rails.root.join("config/faq.yml"))

    expect(entries.map { |e| e["id"] }.uniq.size).to eq entries.size
    entries.each do |e|
      %w[ru kk en].each do |l|
        expect(e.dig(l, "q")).to be_present, "#{e['id']} lacks a #{l} question"
        expect(e.dig(l, "a")).to be_present, "#{e['id']} lacks a #{l} answer"
      end
    end
  end
end
