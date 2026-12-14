# The public pages link the Tailwind build (app/assets/builds/tailwind.css),
# which is generated, not committed. Build it once before a run that has none,
# as `assets:precompile` does in the image.
RSpec.configure do |config|
  config.before(:suite) do
    unless Rails.root.join("app/assets/builds/tailwind.css").exist?
      system("bin/rails", "tailwindcss:build", chdir: Rails.root.to_s, out: File::NULL, exception: true)
    end
  end
end
