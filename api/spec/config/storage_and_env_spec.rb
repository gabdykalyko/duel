require "rails_helper"

# The names STANDARDS §3–§4 give every project, and the old names still read
# so the rename signs nobody out and drops no photo.
RSpec.describe "Storage and environment names" do # rubocop:disable RSpec/DescribeClass
  it "keeps photos on the volume or on S3-compatible storage, never a CDN abroad" do
    services = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/storage.yml"))

    expect(services.keys).to include("local", "s3")
    expect(services.keys).not_to include("cloudinary")
    expect(services["s3"]).to include("service" => "S3", "force_path_style" => true)
  end

  it "signs tokens with DEVISE_JWT_SECRET_KEY, and still with the old name" do
    devise = Rails.root.join("config/initializers/devise.rb").read

    expect(devise).to include('ENV["DEVISE_JWT_SECRET_KEY"].presence || ENV["DEVISE_JWT_SECRET"].presence')
  end
end
