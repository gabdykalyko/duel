# Sports
SPORTS = [
  {
    slug: "tennis",
    name_translations: { "ru" => "Теннис", "kk" => "Теннис", "en" => "Tennis" },
    active: true
  }
].freeze

SPORTS.each do |attrs|
  sport = Sport.find_or_initialize_by(slug: attrs[:slug])
  sport.assign_attributes(attrs)
  sport.save!
  puts "Seeded sport: #{sport.slug}"
end
