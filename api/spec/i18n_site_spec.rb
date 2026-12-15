require "rails_helper"

# The site's words (ADR 0002): what the app says too comes from its bundle
# (app.*, generated), the rest from site.*. A key missing in one language
# shows a "translation missing" to everyone reading that language.
RSpec.describe "The site's translations" do # rubocop:disable RSpec/DescribeClass
  let(:locales) { %w[ru kk en] }

  def keys(locale)
    flatten = lambda do |hash, prefix = nil|
      hash.flat_map do |key, value|
        path = [ prefix, key ].compact.join(".")
        value.is_a?(Hash) ? flatten.call(value, path) : [ path ]
      end
    end
    flatten.call(YAML.load_file(Rails.root.join("config/locales/site.#{locale}.yml")).fetch(locale))
  end

  it "has the same site.* keys in every language" do
    expect(keys("kk")).to match_array(keys("ru"))
    expect(keys("en")).to match_array(keys("ru"))
  end

  it "has every key a site page asks for, in every language" do
    files = Dir[Rails.root.join("app/views/site/**/*.erb"), Rails.root.join("app/views/layouts/site.html.erb"),
                Rails.root.join("app/helpers/site_helper.rb"), Rails.root.join("app/controllers/site/**/*.rb")]
    asked = files.flat_map { |f| File.read(f).scan(/\bt\(\s*"((?:app|site)\.[\w.]+)"/).flatten }.uniq
    expect(asked).not_to be_empty
    missing = asked.product(locales).reject { |key, locale| I18n.exists?(key, locale: locale) }
    expect(missing).to be_empty
  end
end
