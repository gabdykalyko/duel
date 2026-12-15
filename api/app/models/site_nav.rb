# Where the site's menu and links go (layouts/site.html.erb, the pages). ADR
# 0002 moves Duel's signed-in screens from the app's web build (/app/...) to
# pages of the site one PR at a time; until a page exists on the site, its link
# opens the screen under /app, which keeps working (the plan's rule 1).
module SiteNav
  PATHS = {
    rating: "/rating",
    rating_how: "/rating/how",
    ladders: "/ladders",
    league: "/league",
    player: "/players/%{id}",
    # Challenging, writing to, blocking and reporting a player are on their
    # card in the app until the site has them (PR 4 and PR 5 of the plan).
    player_actions: "/app/players/%{id}",
    arena: "/app/arenas/%{id}",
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

  def self.path(key, **args) = format(PATHS.fetch(key), **args)
end
