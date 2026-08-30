FactoryBot.define do
  factory :rating do
    user
    sport

    mu { 1500.0 }
    rd { 350.0 }
    volatility { 0.06 }
    matches_played { 0 }

    # User#seed_default_ratings already creates a row per active sport, and
    # (user_id, sport_id) is unique — reuse it instead of colliding with it.
    initialize_with { Rating.find_or_initialize_by(user: user, sport: sport) }
  end
end
