# Where the site's menu goes (layouts/site.html.erb). ADR 0002 moves Duel's
# signed-in screens from the app's web build (/app/...) to pages of the site
# one PR at a time; until a page exists on the site, its menu item opens the
# screen under /app, which keeps working (the plan's rule 1).
module SiteNav
  PATHS = {
    rating: "/app/",
    rating_how: "/app/rating",
    free: "/app/games",
    new_game: "/app/games/new",
    games: "/app/challenges",
    chats: "/app/chat",
    notifications: "/app/notifications",
    profile: "/app/me",
    support: "/app/me",
    faq: "/faq",
    whats_new: "/whats-new"
  }.freeze

  # Where signing in lands when the visitor was not going anywhere.
  def self.home = PATHS.fetch(:rating)

  def self.path(key) = PATHS.fetch(key)
end
