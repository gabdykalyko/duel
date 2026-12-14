require "rails_helper"

# The public pages are Russian and Kazakh (STANDARDS §6): a key in one and not
# the other shows a "translation missing" to half the visitors.
RSpec.describe "Public page translations" do # rubocop:disable RSpec/DescribeClass
  def keys(locale)
    flatten = lambda do |hash, prefix = nil|
      hash.flat_map do |key, value|
        path = [ prefix, key ].compact.join(".")
        value.is_a?(Hash) ? flatten.call(value, path) : [ path ]
      end
    end
    flatten.call(YAML.load_file(Rails.root.join("config/locales/pages.#{locale}.yml")).fetch(locale))
  end

  it "has the same keys in Russian and Kazakh" do
    expect(keys("kk")).to match_array(keys("ru"))
  end

  it "has as many slides and rules in Kazakh as in Russian" do
    %w[pages.home.slides pages.home.rules].each do |key|
      expect(I18n.t(key, locale: :kk).size).to eq(I18n.t(key, locale: :ru).size), key
    end
  end
end
