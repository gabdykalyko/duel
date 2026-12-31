# Design decisions

A log of choices made during build, with the alternatives we rejected.
The point isn't to argue for them — it's to remember **why** so we
don't second-guess them later when the reasons fade.

## Stack

### The whole site is Rails, the app is iOS and Android
- **Decided 2026-12-15** with [ADR 0002](https://github.com/gabdykalyko/hokage-ops/blob/main/docs/decisions/0002-client-architecture.md)
  in `hokage-ops` (accepted by the owner), which replaces ADR 0001's "the
  product after sign-in is one Expo app, its web build under `/app`".
- **Picked**: the site is all of Duel, public pages and everything after
  sign-in, rendered by Rails: ERB, Turbo (Drive, Frames, Streams), Stimulus
  for the little JavaScript a page needs, Tailwind v4 on `design/tokens.json`.
  At a computer it is a site (a side menu, wide tables, hover); on a phone the
  same templates with a bottom bar. The site signs in with the Rails session
  cookie (`_duel_session`, as the web build did). The Expo app is built for
  iOS and Android only (`platforms: ["ios", "android"]`), with its JWT in
  `expo-secure-store`; its web build and `/app` go, and `/app/*` redirects
  (301) to the matching page of the site. What is on the site and what is in
  the app: [surfaces.md](surfaces.md), a copy of Duel's section in
  `hokage-ops/docs/surfaces.md`; a PR that changes a feature in its "both"
  rows changes both sides or links the task for the other.
- **Order** (`hokage-ops/docs/research/migration-plan.md`, section "v2",
  duel): this record and `surfaces.md`; sign-in and the signed-in layout;
  rating, ladder, league and the player's card; open games, challenges,
  matches, arenas and courts; the chat on Turbo Streams; notifications,
  profile, year, support, FAQ, what's new and deletion; the `/app/*`
  redirects; then the web build is removed. Until a page exists on the site,
  its screen under `/app` keeps working.
- **How the site is built** (PR 2 of the plan, 2026-12-15):
  - `SiteController` (ActionController::Base, layout `site`): a menu down the
    left at 1024 px and up, the app's header and tab bar (Рейтинг · Кто
    свободен · + Вызов · Игры · Чаты) on a phone, «+ Вызов» as a `popover`
    with no script. Signed in only by the session cookie; the terms and the
    onboarding gate every page, as in the app. `noindex` on every page.
  - **The same paths as the API** (`/faq`, later `/players/12`): a page is
    what a browser asks for (`Constraints::SitePage`: Accept leads with
    `text/html` or Turbo's stream type, and the request did not come through
    `/api`). `ApiPrefix` now strips `/api` in every environment, so the
    site's scripts call `/api/auth/...` everywhere.
  - **Sign-in** is a Stimulus controller on `/login` that runs the web
    build's flow against the same endpoints (`POST /auth/telegram`, `POST
    /auth/telegram/session` with the page's CSRF token). Nothing in the
    sign-in, the tokens or the cookie changed.
  - **Words**: what the app says too is generated from `mobile/lib/i18n.ts`
    into `api/config/locales/app.*.yml` (`scripts/build-i18n.mjs`, checked in
    CI), so a page says `t("app.board.you")` where the screen says
    `t("board.you")`; only what the app has no text for is in `site.*.yml`.
  - **JavaScript**: Turbo and Stimulus from `turbo-rails` and
    `stimulus-rails` through `importmap-rails`, served by Propshaft. No Node
    in the image for it, like `tailwindcss-rails`.
  - **Rejected**: the site's pages under a prefix (`/web/players/12`). No
    clash with the API, but the addresses people share would be longer than
    the app's, and ADR 0002 maps `/app/players/12` to `/players/12`.
  - **Rejected**: copying the app's strings into Rails YAML by hand. Two
    places to edit, and they drift the way the hand-written API types did.
  - **Rejected**: Vite for the site's scripts. Nothing on Duel's site needs
    a React island yet; Stimulus through an import map needs no build step.
- **The rating, ladders, league and a player's card** (PR 3, 2026-12-15):
  - What `PlayersController` computed inline is now `Leaderboard` (the
    table, the filters, "where you stand") and `PlayerCard` (the card and the
    one door for the phone); the ladder's "away" rule is `Ladder#set_away`,
    the league's list and withdrawal `League::Season.shown_to` / `#withdraw`
    / `#recap_card_for`, and sending a challenge `Challenge.issue`. The API's
    actions and the site's pages call the same methods; the JSON did not
    change (the request and OpenAPI specs are untouched).
  - The site's forms are plain `button_to` forms through Turbo; a confirm is
    `data-turbo-confirm`, as the app's `confirmDestructive`. A form answers
    with a redirect back and the model's message in the flash.
  - A link to a screen still in the web build (`/app/...`) is loaded by the
    browser, not by Turbo (`turbo:click` in `application.js`): Turbo would
    swap the Expo page into the site's.
  - The site's `limit_per_player` counts on its own key (Rails puts the
    controller in it), so a player has 20 ladder challenges an hour on the
    site besides the API's 20. **Rejected**: a hand-rolled shared counter —
    both numbers are far above a real player's, and Rack::Attack still limits
    the source.
  - **Rejected** for now: challenging, writing to, blocking and reporting
    from the site's player card. Challenging came in PR 4b; writing,
    blocking and reporting are the chat and safety work (PR 5), and until
    then those buttons open the player in `/app`.
- **«Кто свободен»** (PR 4a, 2026-12-15): `/games` and `/games/new` read
  `OpenGameFeed` (the filters, "near me", the viewer's own postings) and
  post through `OpenGame#answer` / `#take_down!`, as the API's
  `/open_games` does.
  - The filters are in the address (`?when=today&courts=3,5&level=mine`),
    so a feed can be bookmarked or sent. "Near me" asks the browser where
    the player is (a Stimulus controller) and opens `?near=lat,lng` for that
    answer only. **Rejected**: remembering the filters per browser, as the
    app does on the phone: a cookie would have to be read on every page, and
    an address that says what it shows is the web's way.
  - The form's place is free text with the listed courts offered by a
    `<datalist>` (the model matches the court, `OpenGame#fill_place_from_court`);
    the time is `datetime-local`, read in Kazakhstan's time.
- **«Игры» and challenging from a card** (PR 4b, 2026-12-15): `/challenges`
  lists the player's games by whose move it is (the app's order: "your
  move", "their move", "finished"), and a player's card has the challenge
  form (when, where with the listed courts offered, a message, rated).
  - What `ChallengesController` and `MatchesController` did inline is now
    the models': `Challenge#accept_by!`, `#decline_by!`, `#cancel_by!`,
    `#schedule_by`, `#attend_by!`, `#report_no_show_by!`, and `Match.report`,
    `#confirm_by!`, `#dispute_by!`, `#correct_by`, `#answer_again!`,
    `#share_for`. A refusal is `ActionRefused` (`:forbidden` → 403,
    `:invalid_state` → 422 in the API; the flash on the site). The API's
    JSON did not change.
  - `GameCard` answers "whose move, which buttons" for the site the way the
    app's screen does; what may actually be done is still only the models'.
  - A result lives on its game's card, so there is no `/matches/:id` page;
    `/challenges/:id` (a notification's link) opens the list at that card.
  - **Rejected**: a page per game. The app has none, a player has a handful
    of open games, and a card with its actions in place is one click less;
    the forms (score, time) open inside the card (`<details>`, no script but
    "+ сет").
- **Weekend arenas** (PR 4c, 2026-12-15): `/arenas/:id` and the list on
  `/league` (`/arenas` goes there). The rules were already `Arena`'s
  (`#check_in!`, `#pause!`, `#start!`, `#record!`, `#cancel!`, `#finish!`);
  the site's actions call them as the API's do.
  - While an arena is on, the page refreshes itself every 10 s, as the app
    polls: a Stimulus controller asks Turbo for the same page, which morphs
    in place (`turbo-refresh-method` is `morph`), and waits while the host is
    typing a score. **Rejected** for now: a Turbo Stream over Solid Cable —
    an arena is a few hours a weekend, a poll is what the app does, and the
    socket work is PR 5's (chat), which this can join later.
  - The host types the score as in the app ("6:4 3:6 10:8", first name
    first); `Arena.read_sets` still decides what counts.
- **Chat, blocking and reporting** (PR 5, 2026-12-15): `/chat` and
  `/chat/:id` (the app's paths), and «Написать», «Заблокировать»,
  «Пожаловаться» on a player's card.
  - The rules moved into the models first: `Conversation.open_by`,
    `#post_by`, `#mark_read_by`, `User#block!` / `#unblock!`,
    `Report.file` (and `#tell_operators`), and the list is `Inbox` (one query
    for the unread counts, one for the previews). The API's JSON did not
    change; four refusals that answered in English by default
    (`cant_chat_with_self`, `chat_blocked`, `cant_send_message`,
    `cant_block_self`) now have ru / kk / en texts.
  - Live: a new message broadcasts a Turbo refresh to the conversation and
    to both players' inboxes (`Message#refresh_pages`, over the same Action
    Cable and Solid Cable as the app's `ConversationChannel`, which is
    unchanged). Each reader's page fetches itself and morphs, so "mine" is
    decided per reader, as the app does from `sender_id`. **Rejected**:
    broadcasting rendered messages (`broadcast_append_to`) — one HTML for
    both people cannot say whose a message is without a script to restyle
    it, and a refresh is one small request per message.
  - The poll stays: while the page's `<turbo-cable-stream-source>` is not
    connected, it refreshes itself every 3 s (the app's interval). The
    message box is `data-turbo-permanent`, so neither a refresh nor the
    poll wipes a half-typed message; it locks while a message is on its
    way.
  - The report form is a popover sheet on the card, as the app's; with
    «Заодно заблокировать» (on by default, as in the app) the card is gone
    afterwards, so it lands on the rating. Unblocking is on `/me` (PR 6),
    as in the app.
- **Notifications and the profile** (PR 6, 2026-12-15): `/notifications`
  and `/me` (the app's paths); the menu's bell, face and «Написать
  разработчику» now open the site's pages, and `/app/me` is no longer where
  an old `/me` link goes.
  - The rules moved into the models first: `Notification#href` (where each
    kind leads; `NotificationSerializer` now reads it, JSON unchanged) and
    `#read!`, `User.photo_upload_error`, `User#follow_court` /
    `#unfollow_court!`, `RecapShare.year_card_for`,
    `Conversation.open_support_for` (its refusal is now
    `errors.support_unavailable`, the same text). Deleting the account is
    `AccountDeletion`, then the session cookie goes.
  - A notification is opened by a POST that marks it read and redirects to
    its `href` — a path of the site, or an announcement's own link. The
    text is the app's `notifications.*`, filled from the same data; a game's
    time is a date ("Суббота, 19 декабря, 19:00"), not "Завтра", because
    the notice stays on the list for days.
  - The switches (privacy, my courts) save at once, as in the app: a tiny
    Stimulus `autosubmit`, and each court is its own form. **Rejected**: one
    privacy form with a «Сохранить» button — a toggle that does nothing
    until a button further down is pressed is not how the app behaves, and
    a forgotten button loses the change silently.
  - The players this one blocked are listed on `/me` with «Разблокировать»:
    a blocked player's card is gone for the blocker on the site too, so the
    card cannot be the place to take it back.
- **`/app/*` redirects to the site** (PR 7, 2026-12-15): every screen of
  the old web build answers with a 301 to the same page of the site, the
  query kept (`?lng=kk` keeps the site in Kazakh). One table,
  `AppRedirectsController::TABLE`, a spec per row and a spec that every
  screen in `mobile/app/` has a row; a path not in it goes to the rating.
  While the image still carries the build, `WebClient` answers `/app/...`
  from the same table, so the static server never hands out its
  `index.html`. The public pages' «Открыть Duel» goes to the site's pages
  directly. **Rejected**: a 302 until the web build is gone — the build is
  not coming back (ADR 0002), and a permanent redirect lets browsers and
  messengers' previews forget the old address.
- **The web build is gone** (PR 8, 2026-12-15): no `expo export --platform
  web` stage in the Dockerfile (and `mobile/` is out of the image's build
  context), no `WebClient` middleware (its three old `web/` addresses are
  redirect routes now), `platforms: ["ios", "android"]` in `app.json`, no
  `react-native-web` or direct `react-dom` (expo-router still pulls
  `react-dom` in as its own peer), and none of the seven `*.web.*` files,
  `WebFrame`, the `Platform.OS === "web"` branches or the CSRF retry of the
  API client. The API keeps `POST /auth/telegram/session` and `GET
  /auth/csrf`: the site's sign-in page uses them.
  - CI's app job now bundles the app for iOS and Android (`expo export`):
    the image's web export had been the only place a Metro error showed
    before a store build. **Rejected**: an EAS build per PR — minutes of a
    paid queue for what a local bundle already proves.
  - The image job reports build time and image size in its summary; the
    numbers before and after are in PR 8.
- **Why**: `/app` at a computer looked like an iPhone emulator (a 760 px
  column and bottom tabs), and the owner's condition is "the web is the web,
  the app is the app". The cost the owner accepted: a screen in both columns
  of `surfaces.md` is written twice; the rules, the API and the tokens are
  shared.
- **Rejected** (in the ADR): Hotwire Native (the screen is a web page inside
  a native frame, App Store 4.2 risk, and the Expo app would be thrown away);
  Expo everywhere with a desktop layout (every wide screen a second
  `*.web.tsx`, 0.9 MB of JS before the first screen, no real tables or links).

### Rails 8.1 API + React/Vite + Expo
- **Picked**: Rails for the backend (developer is fluent), React/Vite
  for web (fastest scaffold), Expo for mobile (closest to React for
  someone with no native experience).
- **Rejected**: Next.js fullstack (would have added a JS backend the
  developer didn't want), Flutter mobile (Dart learning curve).

### Monorepo with `api/`, `web/`, `mobile/`
- **Picked** for solo dev: one PR per cross-cutting change, one git
  history, less repo overhead. Subdirs are independent npm/Ruby
  projects.
- **Rejected**: three separate repos (more friction), Turborepo /
  Nx (premature for one person).

### Jobs, the socket and the counters in Postgres: Solid Queue, Cable, Cache
- **Decided 2026-12-15** (STANDARDS §1 in `hokage-ops`, the owner's standard
  for every Rails app on the server). Replaces Sidekiq + Redis below.
- **Picked**: Solid Queue for jobs, Solid Cable for the chat socket's
  pub/sub, Solid Cache for Rack::Attack and the per-player limits, all in the
  main database (one migration, tables in `schema.rb`, no second database).
  The jobs run **inside Puma** (`SOLID_QUEUE_IN_PUMA=true`, `plugin
  :solid_queue` in `config/puma.rb`); the hourly sweep is a recurring task in
  `config/recurring.yml`, not a Coolify Scheduled Task. Compose loses the
  `worker` and `redis` containers and gets the memory limits from STANDARDS
  §3 (`web` 512m with jobs inside, `db` 256m).
- **Why**: a server with 3.7 GB runs three products. The worker cost about
  330 MB and Redis one more container, for a handful of Telegram messages,
  rating recalculations and deadlines. The queue in Postgres is in the
  nightly backup with everything else, so a restore brings the timers back.
- **The switch loses the jobs that were in Redis.** That is what the sweep is
  for: within an hour of the deploy it finds every deadline that passed and
  hands it to the same jobs. Deadlines still in the future are picked up by
  the sweep once they pass.
- **Solid Cable caveat**: a broadcast made from a short-lived process
  (`bin/rails runner`) may not be written before the process exits. Messages
  are broadcast by the web process, which lives; the chat poll is the
  fallback anyway.
- **Rejected**: keeping Sidekiq with Redis on our own server. It works, but it
  is the one app on the server shaped differently, with the two extra
  containers the standard is there to avoid.
- **Rejected**: a separate `bin/jobs` container. The standard's exception for
  heavy or long jobs; none of Duel's is either.

### Superseded: `--skip-solid` and `--skip-kamal` on `rails new`
- **Superseded 2026-12-15** by "Jobs, the socket and the counters in
  Postgres" above.
- **Picked**: classic Sidekiq + Redis queue path, plan to deploy on
  Render / Vercel rather than Kamal. (The hosting half is superseded: see
  "Hosting" below. Sidekiq and Redis stay.)
- **Rejected**: Rails 8 defaults (solid_queue, solid_cache,
  solid_cable). They're great but we already had Redis on the radar;
  no need to mix paradigms.

### Hosting: one server in Kazakhstan, shared with dentistry
- Decided 2026-10-13. This replaces the Render / Vercel plan above, which was
  never applied.
- **Picked**: one PS Cloud (ps.kz) server in Kazakhstan, with Coolify on top of
  it for push-to-deploy, SSL, logs and database backups. The same server runs
  `dentistry`, so the two projects share one bill. Database backups go to a
  second provider (Hoster.kz), so that one outage cannot take the database and
  its copy together.
- **Why not Render**: Kazakhstan's personal-data law wants citizens' personal
  data stored in the country, and Duel holds phone numbers and profile photos
  of Almaty players. A `.kz` domain is also understood to require hosting in
  Kazakhstan. Neither has been checked with a lawyer. Both point the same way.
- **Why not the other local options**: Yandex Cloud's Kazakhstan region and the
  Russian-owned VPS hosts with Almaty data centres (Timeweb, RuVDS) depend on
  infrastructure in Russia. That dependency was showing as outages at the time
  of the decision.
- **What it fixes on the way**: the two free-plan traps in `deployment.md` go
  away. Redis on our own server persists to disk, so Sidekiq's scheduled set
  survives a restart. The worker is one more container instead of the one
  paid line on the bill. The sweep stays anyway, run as a Coolify scheduled
  task, for the reason given below.
- **Web client from the same server, not Vercel**: same origin for the API and
  the WebSocket, so `DUEL_CORS_ORIGINS` and the separate `VITE_CABLE_URL`
  stop being a trap. A `.kz` domain would rule out Vercel anyway.
- **Photos leave Cloudinary** for PS Cloud's S3-compatible storage, because a
  profile photo is personal data and Cloudinary is abroad. Easiest now, while
  there are no real users to migrate.
- **Unchanged**: EAS builds the phone app. It is a build service, not a host.

### The privacy policy names the country the database is in
- Decided 2026-12-30, after the site audit: the policy said Kazakhstan, the
  server (`hokage`) is in Finland.
- **Picked**: change only the two sentences that named the wrong country, in
  ru / kk / en, and bump the version so consent is asked again. The sentences
  that depend on it (cross-border consent) are questions in `legal.md`.
- **Rejected**: copying the sibling app's promise to move the data to
  Kazakhstan before the public launch. That is the owner's commitment to make.

### Sign-in asks for a code; requiring it is a switch
- Decided 2026-12-30, after the audit: confirming was one tap on a link
  anybody could have sent. The pattern is mybudget's number matching, the
  switch StomDoc's.
- **Picked**: a client that sends `match_code` to `POST /auth/telegram` gets
  two digits to show, and the bot offers them among two others; a wrong press
  cancels. The site and the app send it, and open Telegram by a button under
  the code rather than by themselves, or a phone covers the code before it is
  read. The other two numbers come from the token, so asking again shows the
  same three. `TELEGRAM_CODE_REQUIRED=on` asks every sign-in for a code,
  whatever the client sends; it is off.
- **What this does not stop while it is off**: whoever sends somebody a link
  chooses whether to ask for a code, so a deliberate attacker starts the
  plain kind. It guards against confirming by habit, not against a determined
  one.
- **To close it**: once app builds that show no code are gone, set
  `TELEGRAM_CODE_REQUIRED=on`.
- **Rejected**: requiring the code now (the installed app could no longer sign
  in), and trusting the device label to tell the app apart (the caller writes
  it).

### A collected sign-in answers again for a minute
- Decided 2026-12-30, after the audit: a phone coming back from Telegram could
  lose the one answer that carried the session, and the next poll said the
  time had run out.
- **Picked**: for 60 seconds after the first answer, a poll with the same
  token and secret gets the sign-in again (a new token for the same account).
  Not for an account suspended, deleted or signed out everywhere since. The
  secret never leaves the client that started, so the repeat is its own.
- **Rejected**: an acknowledgement call (installed builds would not send it),
  and storing the issued token to hand out twice (a token at rest for no
  gain: the lost one never reached anybody).

### The app counts its own plural forms
- Decided 2026-12-30, after the audit: Hermes has no `Intl.PluralRules`, so on
  an iPhone i18next asked for `_other` and Russian showed a raw key and an
  English sentence.
- **Picked**: `mobile/lib/plurals.ts`, CLDR's rules for ru, kk and en, put in
  place of `Intl.PluralRules`; `scripts/check-plurals.mjs` holds every ru and
  kk phrase at 1, 2, 5, 21 and 90 in CI.
- **Rejected**: `@formatjs/intl-pluralrules` with its locale data (a package
  and a locale list for twenty lines), and `_other` keys alone (Russian would
  read "2 матчей").

### The system's tab bar, and what was seen stays offline
- Decided 2026-12-30, after the audit of the app.
- **Picked**: `unstable-native-tabs` (Liquid Glass, SF Symbols, the system's
  large text and VoiceOver). «Вызов» becomes a tab with the two options on it:
  a native bar has no button that opens a sheet. Lists keep their last answer
  in the cache directory (`mobile/lib/offline.ts`) with a "no connection"
  banner; it is wiped on every change of token.
- The rating tab keeps an ordinary title: its large one did not fold on the
  simulator, and the fix (one list in every state) has not been seen there.
- **Rejected**: keeping the drawn tab bar with a floating button (none of the
  system behaviour), and React Query's persister with AsyncStorage (two more
  packages, and games and chats do not go through React Query yet).

### A challenge sent by hand says when; where is optional
- Decided 2026-12-30 (the owner let the night's open product questions be
  decided): challenges went out with neither, and the landing promises a time.
- **Picked**: `Challenge.issue` refuses one without a time, on the site and in
  the API. The court stays optional, to be agreed in the chat. Ladder, league
  and arena challenges and those already sent have no time and keep working.
- **Rejected**: a model-wide presence validation (breaks exactly those), and a
  "we can agree in the chat" note with the time left optional.
- The app's form asks for the time too; an older build shows the API's
  sentence and keeps the form, so it still works.

### One image for the API and the web client, the API under `/api`
- **The web build part is superseded 2026-12-15 by ADR 0002 in
  `hokage-ops`** ("The whole site is Rails, the app is iOS and Android"
  above): `/app` is going away, and so are the old `web/` addresses that
  redirect into it. The `/api` prefix stays, for the reason below: the site's
  pages and the API share paths (`/players/12`, `/challenges`).
- **Since 2026-12-15** the web client in this image is the Expo app's web
  build under `/app`; `web/` is gone, and its old addresses redirect into
  `/app` (`WebClient::LEGACY`). The `/api` prefix stays for the reason below.
- Decided 2026-12-14, when Duel was made deployable on the `hokage` server
  next to `dentistry` and `mybudget` (`DEPLOY.md`).
- **Picked**: the Docker image builds `web/` and puts it in the API's
  `public/`. One container answers `https://duel.hokage.dev`: `/api/*` is the
  API with the prefix taken off (the same rewrite the Vite dev proxy does, so
  the web client's `baseURL: "/api"` is unchanged), `/up`, `/cable`, `/avo`,
  `/avo-assets`, `/s/*`, `/rails/*` and `/assets/*` stay at the root, and any other GET gets
  `index.html` with `no-cache` (`api/lib/middleware/web_client.rb`). The phone
  app's base is `https://duel.hokage.dev/api`. Since 2026-12-14 `/app/*` is
  the Expo app's web build (below).
- **Why the prefix and not the API at the root**: the web client's routes and
  the API's overlap — `/players/12`, `/i/:token`, `/challenges` are both. A
  browser opening a link has to get the page, and the API has to get the
  JSON request; the prefix is the only thing that tells them apart.
- **Rejected**: two containers (nginx for the static files, Rails for the API)
  with Traefik routing `/api` by path. One more image and service to keep, a
  strip-prefix middleware in Coolify's labels instead of in code with a spec,
  for no gain at this size. mybudget already serves its SPA from Rails.
- **Rejected**: the API on its own subdomain (`api.duel.hokage.dev`). Brings
  back CORS, `VITE_CABLE_URL` and a second certificate — the traps the
  hosting decision above wanted gone.
- **Photos**: on a Docker volume (`ALLOW_LOCAL_STORAGE=1`) for now. The disk
  on our own server persists, which is the condition that escape hatch was
  written for; S3-compatible storage is still the plan.
- **Note**: `hokage` is a Hetzner server, not PS Cloud in Kazakhstan, so the
  data-residency reason in the hosting decision above is not met by this
  deploy. Fine for a beta; revisit before real users.

### Public pages are Rails, the product is the app
- **"The product is the app" is superseded 2026-12-15 by ADR 0002 in
  `hokage-ops`**: the signed-in product is on the site too, and an action on a
  public page links to the site's page, not into `/app`. The public pages
  themselves stay as described here.
- **Decided 2026-12-14** with ADR 0001 (`hokage-ops`), step 1 of its plan.
- **Picked**: Rails renders what people find by search or open from a link,
  as ERB with Tailwind v4 on the design tokens (`tailwindcss-rails`, no Node;
  `api/app/assets/tailwind/tokens.css` is generated by
  `scripts/build-tokens.mjs` with the other outputs). `PublicController`
  (ActionController::Base, layout `public`), Russian at the bare path and
  Kazakh under `/kk`, hreflang between them, Open Graph on every page:
  - `/` and `/kk`: the landing (what the old welcome page and the rules said);
  - `/i/:token`: a player's public card;
  - `/s/:token` and `/s/y/:token`: a shared match and a shared year, now in
    the same layout, in the sharer's language;
  - `/terms` and `/privacy`: the documents, from `config/legal.yml`.
  An action on a page (open Duel, challenge this player) is a link into the
  app under `/app/...`: a phone with the app installed will open it there
  once the universal links are in (step 6), any other browser gets the web
  build, which signs in and then lands on that page.
- **How the plan maps onto "The player list is closed"**: the plan listed a
  player profile and a match page. They are the card by link (`/i/:token`)
  and the shared match (`/s/:token`): nothing public is reachable by a
  numeric id, so the list stays closed (confirmed with the owner 14.12.2026).
- **Same path, two answers**: `GET /i/:token` is also the API's JSON for the
  clients. `Constraints::PageRequest` gives the page to a request that did not
  come through `/api` and does not ask for JSON first; a messenger's preview
  (`*/*`) gets the page.
- **Search**: closed unless `SEO_INDEXING=on` (the sibling apps' switch), and
  a page about one person is never indexed.
- **Rejected**: the landing and the cards as screens of the Expo web build.
  No HTML before JavaScript runs, so no preview in WhatsApp or Telegram and
  nothing for a search engine; that is ADR 0001's reason for two layers.
- **Rejected**: plain CSS instead of Tailwind for a handful of pages. Lighter
  today, but the standard says Tailwind on tokens, and dentistry's public
  pages are written that way.

### The names every project uses: storage, secrets, origins, Node
- **Decided 2026-12-15**, the rest of duel's rows in the STANDARDS
  deviations table (`hokage-ops`).
- **Storage**: `ACTIVE_STORAGE_SERVICE=local` (the `duel-storage` volume, now
  archived nightly by `hokage-backup`) or `s3` with `S3_*` and
  `force_path_style` (PS Cloud), as in dentistry. The `cloudinary` gem is
  gone: a photo is personal data and Cloudinary is abroad. `aws-sdk-s3` is
  there for the day photos move. No silent fallback, as before.
- **Renamed, value unchanged**: `DEVISE_JWT_SECRET` → `DEVISE_JWT_SECRET_KEY`
  (same `SERVICE_BASE64_128_JWT`, so no player is signed out),
  `DUEL_CORS_ORIGINS` → `CORS_ORIGINS`. The old names are still read, so a
  value set by hand in Coolify keeps working; `ALLOW_LOCAL_STORAGE=1` still
  means local.
- **Node 24 LTS** in `.nvmrc` and the image, one version everywhere.
- **Rejected**: dropping the old names at once. Cleaner, but a deploy where
  the owner had set one by hand would boot with the wrong secret or no
  storage; reading both costs one `||`.

### Links open the app, and the bell reaches the phone
- **Decided 2026-12-15** with ADR 0001 (`hokage-ops`), step 6 of its plan;
  the shape is dentistry's.
- **Universal links**: Rails serves `/.well-known/apple-app-site-association`
  and `/.well-known/assetlinks.json` (`AppLinksController`, from
  `APPLE_TEAM_ID` and `ANDROID_CERT_SHA256`; 404 until the store accounts
  exist) claiming `/app/*`, `/i/*` and `/kk/i/*`. `app.json` declares the
  domain (`associatedDomains`, `intentFilters`). `app/+native-intent.tsx`
  drops the site and the `/app` and `/kk` prefixes, and `app/i/[token].tsx`
  turns a player's card link into their profile. The landing and the
  documents are not claimed: the app has no screen for them.
  - **Since ADR 0002 step 7 (2026-12-15)** the site's own pages are claimed
    too (`AppLinksController::SITE_PAGES`: `/players/*`, `/chat/*`,
    `/challenges`, `/me` and the rest), with `app.json`'s Android
    `intentFilters` kept equal by a spec. The site's paths are the app's,
    except a few `+native-intent.tsx` translates (`/rating` is the app's
    first tab, `/rating/how` its `/rating`, `/ladders` its league screen).
    Signing in, onboarding, the documents and the shared cards stay in the
    browser. A new `intentFilters` needs a new native build.
- **Push**: every `Notification` (the bell) is also pushed to the player's
  phones by `PushNotificationJob` through Expo's Push Service
  (`PushSender`). `push_devices` holds one row per Expo token, moved to
  whoever signs in on that phone, deleted on sign-out, suspension, account
  deletion and `DeviceNotRegistered`. The payload is the kind, the
  notification id and the app path; the visible text is a generic line per
  kind, never a name or a message (STANDARDS §4, §8). The web build has no
  push; the Telegram bot is the second channel.
- **Rejected**: Firebase or APNs directly. Two credentials and two code
  paths where Expo's service is one call, and the standard names it.
- **Rejected**: the actor's name in the push ("Айгерим вызвала вас"). Kinder
  to read, but it puts a person's name on a lock screen and through Expo,
  Apple and Google; the tap shows it behind the player's own credential.

### The API's contract is OpenAPI, and the app's types are generated
- **Decided 2026-12-15** with ADR 0001 (`hokage-ops`, STANDARDS §8), step 5
  of its plan.
- **Picked**: request specs in `api/spec/openapi` (rswag) describe each
  endpoint the app calls, with strict schemas (`additionalProperties: false`,
  so a field added to a response fails its spec until it is documented).
  `api/bin/openapi` writes `api/swagger/openapi.yaml`; `npm run openapi` in
  `mobile/` turns it into `lib/api/schema.d.ts` (openapi-typescript). Both are
  committed and CI fails when either is stale. Screens read through
  `$api.useQuery` (openapi-fetch + openapi-react-query + TanStack Query,
  `lib/client.ts`) on the same credential as before (`lib/session*.ts`).
- **One screen at a time**: the leaderboard and a player's profile are on
  it, with sign-in, sports and the invite card in the contract; the rest of
  `lib/api.ts` (axios, hand-written types) moves screen by screen, deleting
  each hand-written type as its last user leaves.
- **openapi-typescript runs through `npx` at a pinned version**, not as a
  dev dependency: 7.x declares a peer of TypeScript 5 and the app is on 6.
- **Rejected**: writing the schemas by hand in a YAML file. It would drift
  from the code the way the hand-written types did; a schema that a spec
  checks cannot.
- **Rejected**: GraphQL, as in dentistry. Duel's API is REST already, and the
  standard keeps GraphQL only where it exists.

### What only `web/` could do moves into `*.web` files
- **Superseded 2026-12-15 by ADR 0002 in `hokage-ops`**: there is no web
  build of the app any more, so no `*.web.*` files; the site does at a
  computer what these files did.
- **Decided 2026-12-15**, step 4 of ADR 0001's plan, before `web/` goes.
- **Picked**: the gaps that made the web build worse than `web/` are closed
  in the app, a web difference in a `*.web.ts(x)` file next to the native
  one: the browser's date and time inputs (`WhenField.web.tsx`; the native
  picker renders nothing on the web, so a posting could not get a time), copy
  a link where the phone opens its share sheet (`lib/share.web.ts`), the
  Telegram tab claimed inside the click (`lib/telegramWindow.web.ts`) with
  "Open Telegram again", the language from `?lng=`, the browser and the last
  choice (`lib/language.web.ts`; the profile's wins after sign-in, on every
  device), a centred column on a wide window (`WebFrame.web.tsx`). For both:
  the unread count on the Chats tab, notifications follow the API's `href`,
  the player's own card link in the profile, and "sign-in is unavailable"
  when no bot is configured.
- **Rejected**: a desktop layout per screen (wide tables, side columns). The
  screens are phone screens and most use is on a phone; a 760 px column
  reads well at 1280. A screen that needs more width gets its own
  `*.web.tsx` when there is a reason.

### The app's web build under `/app`, from the same image
- **Superseded 2026-12-15 by ADR 0002 in `hokage-ops`**: the app is built
  for iOS and Android only; `/app/*` redirects to the site's pages, and the
  image no longer runs `expo export --platform web`.
- **Decided 2026-12-14** with ADR 0001 (`hokage-ops`), step 2 of its plan.
- **Picked**: the Dockerfile exports `mobile/` for the web (`npx expo export
  -p web`, `web.output: "single"`, `experiments.baseUrl: "/app"`,
  `EXPO_PUBLIC_API_URL=/api`) and puts it in `public/app`. `WebClient`
  answers `/app` and every route under it with `public/app/index.html`
  (`no-cache`), and lets the hashed bundles through to the static server and
  its year-long cache. Same origin as the API, so the web build signs in with
  the session cookie and needs no CORS. `web/` stays at the root until the
  public pages and the wide layouts have moved (steps 1 and 4).
- **Rejected**: `web.output: "static"` or `"server"`. Static pre-renders
  each route at build time with no theme or user, which is the hydration
  error #418 PR #42 ran into; server needs a Node process per product on a
  3.7 GB machine. Search is the Rails pages' job, not the app's.
- **Rejected**: the web build at the root and the public pages under a
  prefix. Links people share (`/i/…`, `/s/…`, a profile) are the public
  pages, so they keep the short paths; the app is behind sign-in anyway.
- **Cost**: the image build runs Metro once more (about a minute and a few
  hundred MB of node_modules in the build stage, none in the final image).

### Superseded: Web and mobile: a separate web client and an Expo app on one API
- **Superseded 2026-12-14 by [ADR 0001](https://github.com/gabdykalyko/hokage-ops/blob/main/docs/decisions/0001-client-architecture.md)
  in `hokage-ops`** (the owner, variant B): public pages are rendered by
  Rails, and the product after sign-in is the one Expo app, built for iOS,
  Android and the web (`/app`, `web.output: "single"`, no Node server). The
  react-native-web objections below no longer hold: Rails does the SEO, and
  `single` has no hydration step to fail. `web/` went away step by step
  (`docs/research/migration-plan.md` in `hokage-ops`, section "duel") and
  was deleted on 2026-12-15, once the app's web build did what it did.
- Decided 2026-10-13, when dentistry chose how to become a web and mobile
  product and the same question was put to Duel.
- **Picked**: what Duel already is. A React SPA in `web/` and an Expo app in
  `mobile/`, both on the one REST + Action Cable API. Screens are written
  twice; rules are not, because every rule lives in the API and both clients
  only render its answers and its errors.
- **Rejected**: one Expo codebase for iOS, Android and web (react-native-web,
  the way Bluesky ships). The web client is an SPA with nothing to rank in
  search, so the rewrite would buy little, and Expo's web output is still the
  weakest of its three targets.
- **Rejected**: Hotwire Native. It wraps server-rendered views, and the API
  renders none. A native shell around web screens also risks App Store
  guideline 4.2, "minimum functionality".
- **Shared with dentistry**: the playbook, not code — EAS profiles, Sentry,
  the shape of the push-token table, the release checklist in
  [deployment.md](deployment.md#mobile-release-checklist).

## Auth

### Devise + devise-jwt with session middleware re-enabled
- **Picked** because it's the documented path for API + JWT (devise-jwt
  README explicitly recommends adding back Cookies + CookieStore for
  Devise's controllers to work).
- **Rejected**: rolling our own JWT auth (more code, more bugs around
  password reset etc.), session-only cookies (poor mobile UX).

### One sign-in for every project: the Telegram bot
- **Decided 2026-12-14** (the owner), before the first deploy, with no real
  users. Signing in and signing up are one act: "Войти через Telegram", then
  "✅ Подтвердить" in the Duel bot. No phone, no code, no password. It replaces
  the phone number and the Telegram Gateway code (both below, superseded).
- **Why: one way in across the owner's projects.** `dentistry` and `mybudget`
  already sign in exactly like this (dentistry's "Telegram-only sign-in for the
  beta", mybudget's "Telegram is the only way to sign in"). The same flow, the
  same env variable, the same webhook and the same mental model means one thing
  to run, debug and explain, and code can move between the three. On top: it
  costs nothing per sign-in (the Gateway charged $0.01 a code and needed a
  topped-up balance), Telegram is near-universal in Kazakhstan, and the
  Gateway reached only numbers with a Telegram account anyway.
- **How** (`TelegramLoginsController`, `TelegramLogin`, `TelegramUpdate`):
  1. The site makes a 32-character token and a secret (`crypto.getRandomValues`)
     and opens `t.me/<bot>?start=login_<token>` inside the click, so no popup
     blocker interferes; the app lets the server make both. `POST
     /auth/telegram` stores the token and a SHA-256 digest of the secret.
  2. The bot gets `/start login_<token>` through the webhook and asks "Войти в
     Duel?" with the device ("Chrome · Windows", "Duel, iPhone") and two
     buttons. "✅" finds the account by Telegram id or makes one; "❌ Это не я"
     closes the attempt.
  3. The client polls `POST /auth/telegram/poll` every 2 s with its secret; the
     first poll after the confirmation gets the JWT (the devise-jwt dispatch
     request, as `/otp/verify` was), once.
- **Why it is safe without the Login Widget's hash.** The widget hands the
  browser a signed blob, so the server has to check an HMAC of it and a
  freshness window. Here nothing signed passes through the client: Telegram
  talks to us directly, and the webhook is accepted only with the
  `X-Telegram-Bot-Api-Secret-Token` that `setWebhook` registered (an HMAC of
  `secret_key_base`, compared in constant time). Replay is closed by the
  secret (the t.me link can be forwarded or screenshotted; the secret never
  leaves the client, only its digest is stored), the single-use claim (an
  `UPDATE … WHERE status = 'confirmed'` that one poll wins), and a 10-minute
  life. A wrong secret looks exactly like an unknown token (410).
- **Rejected: the Telegram Login Widget** (and its `/setdomain` in BotFather).
  It does not exist inside the Expo app — a native app would need a browser
  round trip and a deep link back — and neither sibling uses it. The bot flow
  is the same on the site and in the app. **Rejected: a bot shared with the
  other projects**: Telegram allows one webhook per bot, and players should
  hear from "Duel".
- **Kept**: `users.phone` is an optional profile field now, there for the
  players who turn on "share phone with opponents" — the one door
  (`GET /players/:id`, `User#shares_phone_with?`) is unchanged. Telegram never
  gives us a phone number.
- **Defaults from Telegram**: first and last name and @username at signup, and
  the profile photo (`TelegramPhotoJob`, the largest size up to 640 px, checked
  with Marcel like an upload). Onboarding shows the name to correct and asks
  the city. The @username is refreshed at every sign-in; the name and photo
  are the player's after that.
- **Consent** is still asked at every sign-in: `POST /auth/telegram` refuses
  without `accept_terms`, so nothing reaches Telegram before the box is ticked.
- **Development** needs no bot: without `TELEGRAM_BOT_TOKEN` the link leads to
  a page on the API that stands in for the bot (`Dev::TelegramLoginsController`,
  routed in development only) and goes through the same confirm code. Specs
  stub `TelegramBot` and sign in over the real endpoints
  (`spec/support/api_helpers.rb`).
- **Known limits**: a person without Telegram cannot sign in (acceptable in
  KZ; the same trade the siblings made). In the app the player switches back
  from Telegram by hand — the bot's buttons cannot carry an app link — and the
  app polls at once when it comes to the foreground.

### Superseded: Telegram Gateway is the first delivery channel
- **Superseded 2026-12-14** by "One sign-in for every project" above; the
  Gateway code and `TELEGRAM_GATEWAY_TOKEN` are gone. Kept for the reasoning.
- **Picked**: `OtpDelivery::Telegram`, wired by `TELEGRAM_GATEWAY_TOKEN`. It is
  $0.01 per delivered code — not free, despite the landing page's "free
  testing", which covers only messages to the number you signed up with. That
  is still a fraction of an SMS to a Kazakh number, and it needs no contract.
- **We supply the code, Telegram does not generate it.** The Gateway can issue
  and verify codes itself, but ours is already issued, hashed and
  attempt-limited by `PhoneVerification`; delegating would split those limits
  across two systems that cannot see each other's counters.
- **It reaches Telegram accounts only.** So the app now says which channels it
  can actually send over (`GET /otp/channels`), the clients offer only those,
  and asking for one it cannot send over is refused rather than quietly
  redirected — a person who picked WhatsApp and got Telegram is confused either
  way. Once an SMS provider exists, both appear and the choice becomes real.
- **Not used**: `checkSendAbility`, which charges for a message just to ask.
  Which means a number with no Telegram account is only discovered by trying,
  so the failure has to be worth showing somebody.
- **A refused delivery is an answer, not a 500.** `OtpController` catches
  `OtpDelivery::DeliveryFailed` — one name covering a provider's refusal, a
  timeout and a connection nobody answered — and says which channel could not
  reach the number. It also **destroys the verification it just issued**: the
  per-number ceiling exists to stop somebody burning our money, not to punish a
  person for a gateway that would not answer. Without that, five attempts on a
  number Telegram cannot reach locked it out for an hour and then reported
  "too many codes" to someone who never received one.
- **Sending stays inside the request** rather than moving to a job. A job would
  have to answer `sent: true` before it knew, which is the exact failure the
  adapter was written to avoid; the timeouts are short instead.

### Superseded: the phone number is the account
- **Superseded 2026-12-14** by "One sign-in for every project" above: the
  account is a Telegram id, the phone an optional profile field. Kept for the
  reasoning.
- **Picked**: signing up and signing in are one act — enter a Kazakh mobile,
  receive a six-digit code, prove it. There is no password anywhere, and email
  is an optional field that authenticates nothing.
- **Why**: it is the local norm, and every SIM in Kazakhstan is registered to a
  named person, which makes a verified number the closest thing to identity
  this product can reach. An email takes ten seconds to invent and proves
  nothing — and optional verification would have been sparsely adopted, leaving
  the trust signal on a minority of accounts. Making the number the account
  makes verification universal by construction.
- **Timing**: done before the first deploy, with no real users to migrate. Any
  later and every existing account would need reconciling by hand.
- **What is left of Devise**: the JWT plumbing only — `jwt_authenticatable` and
  the denylist. `devise_for :users, skip: :all` keeps the mapping warden needs
  and generates none of the routes. `POST /otp/verify` is the dispatch request,
  so the token is issued exactly as it was before.
- **Delivery is multi-channel from the start**: SMS, WhatsApp and Telegram all
  carry codes in Kazakhstan, and the two messengers cost a fraction of a text.
  Baking the channel into the interface stops SMS quietly becoming the only
  path. `OtpDelivery` picks an adapter by configuration, so development prints
  the code to the log and tests capture it — no provider account needed to
  build or run any of this.
- **Codes are never stored**, only bcrypt digests, at a cost lowered in test.
  Five attempts per code, five sends per number an hour enforced in the
  database — authoritative even with a cold cache — with rack-attack in front.
- **Known limits**: a delivery failure locks somebody out entirely, which a
  password never did; Kazakh operators recycle numbers, so a reassigned number
  inherits an account; and a registered SIM is a strong signal, not proof —
  grey-market numbers exist and people use each other's phones. Build trust on
  it, but no policy that treats it as identity itself.

### Superseded: email signup, phone-OTP as verification only
- **Picked**: ship email auth now. Phone-OTP is the CIS norm but adds
  SMS-provider integration cost and complexity.
- **Planned**: phone-OTP, as a way to *verify* an account rather than to
  sign in to one. Verification is additive — a `verified_at` stamp and a
  one-time-code model, with Devise, JWT and password reset untouched.
  Phone-as-login would replace the authentication scheme: Devise keys off
  email, `validatable` requires an email and a password, and reset runs
  through the inbox. Only take that on if the funnel shows people
  abandoning signup over the email, which is a question for alpha data.
- **Prerequisite**: request throttling. Every OTP send costs money, so an
  unthrottled endpoint is a way for a stranger to spend the SMS budget one
  request at a time. There is no throttling anywhere in the app today —
  login included, where passwords can be guessed at leisure.
- **Provider note**: pick one with local delivery to Kazakh numbers.
  International routes into KZ cost more and are filtered by operators.
  Verify per-message price and real delivery on test numbers rather than
  trusting a price list.

## Ratings

### Glicko-2
- **Picked** for: built-in rating-deviation (RD) and volatility,
  natural handling of new players (high RD = big swings to find their
  level), well-documented, used by Lichess, USCF, etc.
- **Library**: `glicko2` gem. ~200 lines of math, rock-solid algorithm,
  no need to vendor.
- **Rejected**: Elo (single-number, fixed K-factor — wrong for new
  players), TrueSkill (better for teams, overkill for 1v1).

### +400 mu gap cap
- **Picked** as anti-sandbag policy: when `|mu1 − mu2| > 400`, the match
  is recorded but ratings don't change. Inspired by DUPR's same-tier
  rule (their cap is 1.0 on a 0–8 scale, equivalent here).
- **Why 400 specifically**: at 400 points apart, Glicko-2 already gives
  the favorite a >90% expected win, so the resulting movement is tiny
  anyway — making the cap explicit removes ambiguity for users.
- **Rejected**: dual-reporting (DUPR's stricter approach — both players
  submit, must agree). Too much friction for casual play; revisit if
  collusion ever shows up.

### Winner reports + 48h auto-confirm
- **Picked**: same model as UTR's casual flow. Either side reports;
  opponent has 48h to confirm or dispute, otherwise auto-confirm.
- **Rejected**: independent dual-report (DUPR), photo-of-scoreboard
  (high friction). We can add later if the trust assumption breaks.

### Provisional ratings: no number before five matches
- **Picked**: a rating is withheld — the API sends `score: null` and clients
  show `NR` — until five confirmed matches. Glicko-2 already knows how little
  it knows: that is the rating deviation, which starts at 350. The UI used to
  throw that away and show a confident `1500` to someone with no matches at
  all. Measured on this codebase, a newcomer's first win moved them from 1500
  to 1724.8; publishing the first number as a rating is the number lying.
- **Follows** UTR's estimated → reliable progression and DUPR's NR
  initialization, both of which our audit found we were missing.

### A self-assessment seeds the search, it is not a rating
- **Picked** (since 20 October, see "Levels are NTRP"): onboarding asks for
  an NTRP level, or about behaviour for whoever does not know theirs, and maps
  the answer to the middle of that NTRP band through
  `Rating#apply_self_declared_level!`. It never touches the deviation, and it
  is refused once the rating is calibrated — by then results know better than
  an opinion.
- **Rejected**: letting a player type their own rating. The leaderboard would
  become a list of self-assessments rather than results.
- **Why this is safe**: Glicko-2 scales an opponent's influence by that
  opponent's deviation. Measured here, a settled player (RD 60) moves ±29.9
  against an equally settled opponent but only ±9.1 against someone at RD 350.
  An optimistic self-assessment therefore costs an established player about a
  third of a normal match, and corrects itself within a handful of games. No
  extra damping was needed; `rating_recalculator_spec.rb` pins the property.

### Levels are NTRP, the scale Almaty's tournaments use
- **Picked** (20 October 2026): every level in Duel is NTRP 2.0–5.5 in half
  steps (`Ntrp`) — the onboarding answer, a posting's level range, the
  leaderboard filter, "My courts" matching. Almaty's amateur tournaments are
  announced as "up to 3.0 NTRP", "up to 3.5" (INOI Tennis League), so it is
  the language players already have. Glicko-2 stays the rating; NTRP sits on
  top: each half step is a 150-point band with 3.5 starting at 1500, a named
  level seeds the middle of its band, and a calibrated rating shows the band
  it is in as "≈ NTRP 3.5". The bands are a first guess, to be checked against
  coaches' own NTRP for their players once the first leagues run.
- **Changed**: the onboarding used to refuse a number, and the four words it
  offered (beginner…pro) were Duel's own. Asking for NTRP is a number — but
  one that players get from coaches and tournaments, not invent, and it only
  seeds a provisional rating (the entry above still holds). Who does not know
  theirs answers the three questions, now mapped onto NTRP.
- **Then the rating itself went onto the NTRP scale** (same day): players see
  `3.5 + (mu − 1500) / 300` with two decimals (`Ntrp.scale`), truncated so
  the number never shows a step its band has not reached — "3.62" is a solid
  3.5, a match moves it by "+0.04", the 400-point gap rule reads 1.33. The
  1500-style number no longer appears anywhere players look. This is how DUPR
  and UTR present theirs: one familiar scale, decimals for precision.
- **Rejected**: dropping the computed rating and keeping only NTRP. Half
  steps cannot order a club, self-declared NTRP is the thing tournament
  organisers already fight (players under-declare to win a category), and a
  level that never moves gives nobody a reason to come back. The rating is
  what makes "NTRP, proven by matches" possible; it is shown, but not as a
  separate number with its own scale.
- **Rejected**: calling it "your NTRP". It is Duel's rating on the NTRP scale,
  not a USTA rating; the copy says so.

### Onboarding asks about play, not about years or a number
- **Picked**: three questions — do you beat a typical club player, do you play
  tournaments, does your serve land — scored in `SelfAssessment` and mapped to
  a band. The first question carries most of the weight because it is the one
  thing an amateur can report accurately about their own strength.
- **Rejected**: "how many years have you played". A decade of weekend games
  says little; the question feels answerable and measures nothing.
- **Rejected**: letting the player type a rating. See the entry above.
- **Skipping is an answer**: `onboarded_at` is stamped either way, the rating
  stays at the 1500 default with the deviation wide open, and we stop asking.

### A dispute ends by itself: one correction, then the match is written off
- **Picked**: disputing sends the match back to the reporter, who gets exactly
  one chance to fix the score; the 48h clock restarts on the corrected version.
  If the opponent disputes again, or nobody corrects within seven days, the
  match becomes `voided` — it counts for nobody, no rating moves, and the
  challenge is freed so the pair can record the game again.
- **Why**: most disputes are a misremembered score and end at the correction. A
  real disagreement ends without anyone having to arbitrate it, which is both
  fairer and cheaper than the alternative.
- **Rejected**: both players submitting a version (that is the dual-reporting
  we already turned down as too heavy for casual play), and an admin settling
  each dispute in Avo — fine for a closed alpha, but it does not scale and it
  makes the founder the referee.
- **Previously**: `disputed` was a dead end. No transition out, the rating never
  applied, and the challenge stayed on `played` so the game could not be
  recorded again. After provisional ratings shipped it also meant a single
  dispute could hold a player in NR indefinitely.

### The player list is closed; one card is public, by link
- **Picked**: `/players` and `/players/:id` require an account. The list carries
  real names, cities and districts, and in a single-city community anyone being
  able to walk it is a safety question rather than a marketing one.
- **Cost**: it closes the cheapest channel this product has — somebody sharing
  "look, I'm fourth in Almaty" in a chat. So each player carries an unguessable
  `invite_token` and `GET /i/:token` serves that one card, with the same privacy
  toggles and no contact details. A card you were handed, not a list you walk.

### A hidden surname reads as "Айгуль С.", not "Айгуль"
- **Picked**: first name plus last initial when `show_full_name` is off.
- **Rejected**: display names or nicknames. People arrange to meet a stranger at
  a court; a nickname removes the accountability that makes that tolerable, so
  anonymity here makes safety worse rather than better.

### Glicko-2 on its own scale (fixed 13 October 2026)
- **Found**: `RatingRecalculator` built `Glicko2::Rating.new(1500, 350, …)`,
  but the gem's constructor takes Glicko-2's internal scale,
  `(r − 1500) / 173.7178`. Every recalculation since Sprint 2 ran on numbers
  173 times too large: one win at RD 90 moved a player 145 points where
  Glickman's equations give about 30.
- **Fixed**: `Glicko2::Rating.from_glicko_rating` in, `to_glicko_rating` out.
  A spec pins the result to known values (two settled equals move ±10, two
  new players +162 / RD 290), and another runs Glickman's worked example.
- **Not migrated**: there are no real players yet; ratings computed before the
  fix are not recomputed. Recompute from `matches` in played order if that
  ever matters.

### Every match keeps what it did to the ratings
- **Picked**: `matches.rating_changes` (jsonb) — mu, RD and volatility before
  and after for both players, plus `matches_played_before`. Clients get
  `rating_deltas`, nil for a player who was still calibrating.
- **Why now**: it cannot be reconstructed later. It is what a "+12", a share
  card, and undoing a match (Lichess refunds points lost to a banned player
  the same way) all need.

### A rating left alone grows less certain
- **Picked**: `ratings.last_rated_at` and `Rating#current_rd`, Glicko-2's own
  inactivity rule with Lichess's period length: a settled RD of 60 drifts to
  about 110 over a year away, capped at 350. Applied when a match is rated and
  when confidence is shown; the stored RD only changes with a match.
- **Rejected**: a nightly job that rewrites every RD — more writes, same
  answer, and a lost run would be silent.

### Collusion is already capped by the +400 rule
- **Measured**, not assumed: two players agreeing that one always wins reach a
  441-point gap after **two** matches, at which point the cap freezes both
  ratings; the winner stops at 1720. A fresh accomplice is worth another 100
  points (two more matches, to 1819) and costs an account. Re-measured on
  13 October 2026 after the Glicko-2 scale fix below; before it the figures
  were 409, 1705 and 70, and the conclusion is the same.
- **Bonus property**: only applied matches increment `matches_played`, so a
  colluding pair banks two counted matches and stops. You cannot leave NR by
  collusion — five counted matches require real opponents inside your range.
- **Not building**: opponent-diversity weighting (UTR and DUPR both have it).
  Revisit if real abuse appears; for a closed alpha a query over pairs with a
  suspicious share of matches between them is enough.

### The score does not affect the rating
- Glicko-2 is win/loss only: 6:0 6:0 and 7:6 7:6 move the rating identically.
  The score is kept because it is the only evidence a dispute can point at, it
  makes match history readable, and margin-of-victory weighting would need the
  history. If reporting friction ever shows up in the funnel, making the score
  optional is the first thing to try.

### No peer-rating ("lower / correct / higher") yet
- **Considered** Playtomic's pattern of asking players to rate
  opponent's true level after each match. Powerful, but adds a UI step
  and a separate signal source. Glicko-2's RD already does most of the
  work for free.

### Turning up is a fact, not a review
- **Picked**: an agreed game has reminders (a day and two hours before, in-app
  until push lands), an "I'll be there" from each side, and a no-show that the
  player who came records within a week of the time. A profile shows
  "Явка: 14 из 15" — games played against no-shows and calls-off inside the
  last day. Playtomic and Footy Addicts both count this; Meetup's figures put
  no-shows on free events near 30%.
- **Rejected**: star ratings of people (still, see Known gaps in the roadmap),
  and a confirmed "I'll be there" from both before a no-show can be recorded —
  the point is the game somebody did not come to.
- **Trust**: a no-show is one side's word. The other side is told at once and
  can report it; the counter is a fact the operator can audit in Avo.
- **2026-12-16 (security audit): only for a time the absent player agreed
  to.** Either player may move an agreed game (`schedule_by`), so one could
  move it to a minute from now and record the other as absent — on a ladder
  that took their place. A no-show, and a late call-off, now count against a
  player only if the time is the one the challenge was accepted with, they set
  it themselves, they said "I'll be there" to it, or it was set at least a day
  (`Challenge::TIME_NOTICE`) before the game (`Challenge#time_agreed_by?`,
  `challenges.time_set_by_id` / `time_set_at`). The rejection above stands: a
  time agreed in any of these ways needs no "I'll be there".
  **Rejected**: moving a time only once the other confirms — a second state
  machine for every game, and a league pairing could not get a time at all
  without both online.
- **Either player may call off an agreed game.** Before, only the sender
  could, so the one who accepted had no way out but not to come.

### Reliability, even matches and a level on a posting
- **Reliability** is the current RD read as a percentage, 0% at 350 and 100%
  at 50 (DUPR and UTR show the same idea). It fades with time away because
  the RD does.
- **Even match** is Glicko's expected score between 35% and 65% (WTN's "game
  zone"). The exact percentage is shown only between two calibrated players —
  it is a score in disguise.
- **A posting may name a level range** in the four onboarding bands; the band
  of a player comes from their mu. It is advice, not a gate: Playtomic lets a
  player outside the range ask, and here the author picks anyway.
- **Not yet**: rated versus friendly games, which needs a match that does not
  move ratings.

### A league is seasons of ordinary games
- **Picked**: a flex league (UTR Flex, Ultimate Tennis): a season of a few
  weeks in one city, players split by rating into divisions of `division_size`
  (3–8, groups as even as the numbers allow), everyone in a division plays
  everyone, at a time the pair arranges. Each pairing is an accepted
  `Challenge` with `league_division_id`, so arranging, reminders, no-shows,
  recording and confirming are the loop that already exists, and a league
  match is a rated match.
- **Table**: 3 points for a win, 1 for a loss — turning up is worth something —
  then set difference, game difference, wins. Computed from confirmed matches,
  never stored until the season closes.
- **Closing**: `CLOSE_AFTER` (72 hours) after the last day, so a result
  reported at the deadline can still be confirmed (auto-confirm is 48 hours).
  `LeagueSeasonCloseJob` is scheduled on start, `OverdueSweepJob` catches it if
  lost, and Avo can close early. Unplayed pairings lapse; places are fixed.
- **Run by hand for now**: the operator creates the season, splits and starts
  it in Avo. Sign-up and the tables are in both apps. No fee, no promotion or
  relegation between seasons yet — the research suggests a season fee is the
  first money, after the product is ready.
- **Setting a time is its own action** (`PATCH /challenges/:id/schedule`): a
  pairing starts with none, and any agreed game can move. Moving it asks both
  players to confirm again and restarts the reminders.

### A result goes to WhatsApp and Telegram as a link, not a file
- **Picked**: `POST /matches/:id/share` gives a player a link, `/s/<token>`,
  that both messengers unfurl into a 1200×630 card from the page's Open Graph
  tags. The API draws it (`MatchCard`, SVG rasterised by libvips, which it
  already has for photos; DejaVu for Cyrillic and Kazakh). The card's button
  opens the sharer's public invite card, in the sharer's language.
- **Why a link**: one tap in either app, the picture comes with it, and the
  link keeps working as an invitation after the chat scrolls on. A downloaded
  image would be a dead end.
- **Privacy**: one link per player per match (`match_shares`), carrying only
  the sharer's rating change; names as `PublicUserSerializer` shows them to a
  signed-in stranger; no phone, no city, no opponent's rating. A voided match,
  or a sharer who is suspended or deleted, takes the card down.
- **libvips**: Active Storage blocks untrusted loaders process-wide; the card
  unblocks only the in-memory SVG loader, which only it feeds.

### Limits on a person, and a fuse on the code bill
- **Per player**: Rails 8 `rate_limit` keyed by the signed-in user, on
  Rack::Attack's store (Redis in production): 30 messages a minute and 500 a
  day, 20 challenges, 20 new conversations and 20 responses to postings an
  hour, 10 postings, 30 share links. Rack::Attack limits a source; this limits
  an account, which is what stops one person writing to the whole city.
- **Codes** (until 2026-12-14): a growing wait between codes and a daily fuse
  (`OTP_DAILY_CAP`) against SMS pumping. Gone with the codes: a Telegram
  sign-in costs nothing to send, and Rack::Attack limits how many a source may
  start (`config/initializers/rack_attack.rb`).

### "Write to the developer" is a chat, not a form
- **Picked**: a button in the profile (and the web footer) that opens a
  conversation with the developer's own player account — `SUPPORT_USER_ID`, or
  the first admin. It opens accepted, without the one-message limit, with a
  greeting in the player's language sent from that account. The developer
  answers from the ordinary app; both sides see "Разработчик Duel" on it.
- **Why**: Duel is small and made by one person, and saying so is the point
  of difference from apps that read like a form. The chat already existed; a
  ticket system or an email address would be a wall.
- **Blocks apply**: the developer can block an abusive player like anyone can.

### The operator speaks rarely, and in the player's language
- **News** (`Announcement`) is written in Avo and sent once, as one
  notification per player — everyone, or one city — in their language with
  Russian as the fallback, linking only inside the app. `MIN_INTERVAL` keeps it
  to one a week: a channel that is not abused is one people read.
- **Milestones** speak only at moments that matter and only once each; an
  "upset" needs two calibrated ratings, since a gap between guesses means
  nothing.
- **What's new** and **Questions and answers** live in YAML next to the code
  (`config/changelog.yml`, `config/faq.yml`) in three languages, served by
  the API to both clients — one source, reviewed like code.

### "Would you play them again?" is a private filter, not a rating
- **Picked**: one private yes / no per player per confirmed match
  (`match_feedbacks`). A no keeps that player's postings out of the answerer's
  own "who's free" feed (`User#not_again_ids`); nothing else changes, and
  nobody — the opponent least of all — sees the answer.
- **Rejected**: anything visible about a person, for the reason the roadmap
  gives against star ratings: on a small community it is noise, and it
  invites retaliation for a loss. Something that was really wrong goes to a
  report.

### «Завсегдатай корта»: matches linked to a court by their text, counted on read
- **Picked**: a challenge keeps its free-text place, and `Challenge#link_court`
  links the listed court the text names (`Court.matching`: the label the form
  offers, the bare name, or the name followed by more, preferring the
  challenger's city); a posting's own court wins while the place is the
  posting's. `CourtRegulars` then counts confirmed matches per court over 90
  days with one grouped query, from three matches up, a tie to whoever played
  there last (Strava's Local Legends). Only players on the leaderboard can
  hold it; becoming it is told once per court, losing it is not told at all.
- **Rejected**: making the court a required pick from the list — a court we
  have not listed must never make a challenge unsendable. And storing the
  title: a stored holder needs a job to take it away, while a count over a
  window lapses by itself when somebody stops coming.

### "Near me" is distance to the court, and the player's place is never kept
- **Picked**: the feed measures from where the player is now to each
  posting's court (`courts.latitude/longitude`, filled by the operator from
  2GIS), nearest first, postings without a listed court last as "distance
  unknown". The position travels as `near=` on that one request, rounded by
  the clients to two decimals (about a kilometre), is filtered from the logs
  and stored nowhere; the device remembers only that "near me" was on. The
  other filters — when (next 3 hours, today, tomorrow, week), which courts,
  my level — combine with it and are remembered on the device. A place typed
  by hand that names a listed court is linked to it, so it can be measured.
- **Rejected**: distance between players (a stored home location, or the
  author's position on the posting). Nobody goes to another player's house;
  they go to a court — and a map of where people are is the one thing a
  small-city app must never hold. Also rejected: a district filter instead of
  location. It answers "near me" badly at a district's edge, and the court
  chips already cover "I only play at these two".

### One brand colour: clay (superseded)
- Replaced on 2026-12-14 by "Night court" below; kept so the order of
  events is readable.
- **Picked**: terracotta `#a54a28` (web `--primary`, `oklch(0.52 0.13 40)`)
  on web, in the app and on the share cards — the colour of a clay court, so
  it says tennis without a logo, and it stands out among the blue and green of
  a messenger's chat list. White on it is 5.8:1 (WCAG AA). The app's purple
  and the cards' purple gradient went (20 October design review).
- Because clay sits close to red, red is kept for errors and the unread badge
  only; "Block" is a quiet link beside "Report", not a red button next to
  "Challenge".
- Interface icons are icons — lucide on web, Ionicons (and MDI's balance for
  "even match") in the app through `components/Glyph.tsx` — not emoji, which
  render differently on every phone and as boxes without an emoji font. 🏆 and
  🔥 stay where they are feelings in a sentence rather than controls.
- **Rejected**: purple, the app's colour until then — it is every other
  app's colour and means nothing about tennis.

### Night court: one set of tokens, the phone's theme, two fonts
- Decided 2026-12-14 after the design audit (direction A, "Ночной корт", with
  the owner's adjustments). Replaces clay above.
- **Picked**: one source of colours, radii, spacing and type sizes,
  `design/tokens.json`; `scripts/build-tokens.mjs` writes
  `web/src/tokens.css` and `mobile/lib/tokens.ts`, and CI fails when they
  differ from the JSON (`--check`). The outputs are committed because the
  image build copies only `web/`.
- Two themes, chosen by the phone's system setting and nothing else: dark
  "night court" (`#0B0E13`, ball `#D6F33B`, signal orange `#FF6A2B`) and a warm
  light theme with the same names. Orange carries dark ink, never white
  (white on it is 2.9:1); orange *text* is `hotText` (`#B83A08` light,
  `#FF7A40` dark). Every text pair is AA; both themes were checked for glare
  outdoors, which is where the app is used.
- Unbounded for numbers (rating, place, score) and short headings only;
  Inter for every other word, because Unbounded is wide and Kazakh labels are
  long. Both are self-hosted (woff2 on web, ttf through `expo-font` in the
  app) from their OFL releases, not npm packages.
- Motion is short and transform-only. No `backdrop-filter`, no large blurred
  shadows: they cost frames on a mid-range Android, and the phone is the
  target.
- **Rejected**: direction C ("scoreboard") as a whole — its caps tabs truncate
  in Kazakh; its section chips and "who is catching you" line were kept.
  Direction B's glass surfaces — blur is slow on Android, so B gave only its
  warmth to the light theme. A manual theme switch — one more setting, and
  the phone already knows. Fonts from `@fontsource`/`@expo-google-fonts` — a
  dependency for a file that never changes.

### One name per section, and a centre "+ Вызов"
- **Picked**: Рейтинг / Кто свободен / Игры / Лига / Чаты / Профиль
  (`sections.*` in both bundles) — the same words in a tab, a heading and the
  desktop nav. On a phone (web ≤640px and the app) the bottom bar is Рейтинг ·
  Кто свободен · **+ Вызов** · Игры · Чаты; "+ Вызов" opens a sheet with "Call
  out a player" and "I'm free". Profile is the avatar in the header, the
  league a chip on the leaderboard. The web footer is hidden on a phone when
  signed in; its links moved into the profile.
- **Rejected**: a sixth tab for the profile (it truncated every label, as the
  notifications tab did), and a hamburger menu (hides the two things a player
  does: find an opponent, say they are free).

### The leaderboard knows where you stand
- **Picked**: `GET /players` returns `meta.you` — your place among the
  ranked players with the same filters, and the players directly above and
  below with the gap in NTRP — so the pinned "Вы · #5 · до #4 0.12" bar and
  "who is catching you" come from the API, not from a client counting a page.
  `standing=ranked|calibrating` splits the list into the podium table and the
  newcomers chip; without it the old combined list comes back, so store builds
  keep working. Ties break on `ratings.id`, the same in the list and in the
  place.
- Movement arrows (▲▼) are not shown: there is no weekly snapshot to compare
  with yet, and an arrow made up from nothing is worse than none. They come
  with the snapshot.
- **Rejected**: computing the place in the client from the loaded page — wrong
  as soon as the list is paginated or filtered.

### A session ends only when the API says so
- **Picked**: both clients drop the stored token (the web build: its
  session) only on a 401 from `/me`.
  Any other failure (no network, 429, a deploy) keeps it and shows "Can't
  reach Duel — you're still signed in" with a retry.
- **Rejected**: the old behaviour — any error wiped the token, so opening the
  app on the metro signed you out and cost a new SMS code.

### The web build signs in with a cookie, the phone with a token
- **2026-12-15, ADR 0002 in `hokage-ops`**: the cookie is now the Rails
  site's session; the web build that used it goes away. Nothing about the
  credentials changes: the site's sign-in polls the same
  `POST /auth/telegram/session`.
- **Decided 2026-12-14** with ADR 0001 (`hokage-ops`, STANDARDS §2), which
  approved this change to the sign-in.
- **Picked**: the web build of the app polls `POST /auth/telegram/session`
  and gets the Rails session cookie (`_duel_session`: httpOnly, SameSite=Lax,
  Secure in production, 30 days). No token is ever handed to a script on
  the page. The phone app polls `POST /auth/telegram/poll` as before and keeps
  its JWT in `expo-secure-store`. The difference lives in one place on the
  client: `mobile/lib/session.ts` and `mobile/lib/session.web.ts`.
- **CSRF**: a request signed in by the cookie carries `X-CSRF-Token` (from
  `GET /auth/csrf`, renewed by the sign-in). A Bearer request needs none (a
  browser never attaches the header by itself), nor does an anonymous one
  (it acts as nobody and gets its 401). The cookie sign-in always checks it,
  so another page cannot sign a visitor in as somebody else (login CSRF).
- **The chat socket** opens on the cookie when no token is given; the
  allowed origins keep other sites from opening one on a visitor's cookie.
- **A suspended or deleted player's cookie stops working** on the next
  request (`User#active_for_authentication?`), as their token does.
- **Rejected**: the JWT in `localStorage` (what `web/` does, and the web
  branch of `mobile/lib/api.ts` did): any script on the page can read it,
  and one XSS signs the attacker in for 30 days.
- **Rejected**: the JWT in a cookie that the API reads instead of the
  session. Same protection, but a second credential format to revoke and
  test, and Devise already speaks sessions.

### Consent is asked at every sign-in, and recorded with its version
- **Picked**: terms of use and a privacy policy in `api/config/legal.yml`
  (one text for both clients, one `version`); "I am 18 or over and accept…"
  ticked before Telegram is opened, and required by `POST /auth/telegram`
  (until 2026-12-14 by `POST /otp/verify`, before the code was spent); `users.terms_accepted_at` / `terms_version` as proof; a new
  version blocks both clients until it is accepted. The operator's name and
  address come from the environment. Written without a lawyer — what is left
  to check is in `docs/legal.md`.
- **Rejected**: asking only new people. The answer would tell anybody whether
  a number (now a Telegram) has an account. And an implied "by continuing you agree" with no
  box: the law asks for consent, and a record of it is worth one tap.

### "My courts": follow a court, not a radius
- **Picked**: a player ticks up to ten courts on their profile
  (`court_follows`) and hears in the bell when somebody posts a game at one —
  not the author, nobody blocked either way, nobody gone, nobody who said they
  would not play the author again, nobody the level range leaves out, and at
  most three times a day (`CourtFollowersJob`). A court never shows who
  follows it. When push lands, this is the second notification to send after
  `arena_paired`.
- **Rejected**: "tell me about anything within 3 km". It needs the player's
  location stored, which "near me" was built to avoid; and players mostly
  play at two or three courts they already know.

### A friendly is agreed before the game and stays friendly
- **Picked**: `challenges.rated` (and `open_games.rated`, inherited by the
  challenge that answers a posting), default on, chosen when the challenge or
  posting is sent and fixed afterwards. A friendly is recorded, confirmed and
  disputed like any match, counts for turn-up and the court regular, and gets
  `rating_outcome: friendly` from the moment it is recorded; the
  recalculation never touches it. League and ladder games are always rated;
  arena games are created rated.
- **Rejected**: choosing at recording time, or letting either player switch
  it later — then every loss is a friendly. And making friendly the default:
  the rating is the point of Duel; a friendly is the exception you ask for.

### The weekend arena: pairs from a queue, scores from a host
- **Picked**: Lichess's arena on real courts. Players check in on the day;
  when a court frees up, the longest-waiting player goes on it with the
  waiting player closest in rating — not their last opponent if anybody else
  is waiting, and never somebody either of them blocked. Points reward
  playing: a loss 1, a win 2, a win from the third in a row 3. A host named
  in Avo starts it, enters each score and closes it; a host's score is final,
  so each game becomes a played challenge and a confirmed match at once and
  moves ratings. The arena page polls every ten seconds.
- The host does not play in their own arena: nobody enters the score of
  their own game. A no-show is called off with who was missing; they go on a
  break and the one who came goes back to the front. A suspended or deleted
  player leaves every arena still on (`OpenCommitments`). An arena that never
  started can be called off, and the sweep closes it if nobody does.
- **Rejected**: a bracket or Swiss rounds — a round waits for its slowest
  court, and on amateur courts that is most of the afternoon. And players
  entering their own scores with the usual confirmation: at a live event the
  next pair is standing at the net, and the host is there anyway.
- No push yet, so a player learns their court from the page (or the bell).
  When push lands with the deploy, `arena_paired` is the first notification
  to send.

### A season's numbers are its league matches only
- **Picked**: a season recap counts the confirmed matches of the player's own
  division in that season (`Recap.new(user, season:)`), and its card leads
  with the place; it can be shared only once the season has finished, when the
  place is final.
- **Rejected**: every match in the season's weeks. A friendly with somebody
  outside the league would then sit next to a league place it had nothing to
  do with, and the "3–1" on the card would not be the record in the table.

### Club ladders: a refusal is a loss, going away is not
- **Picked**: ClubSpark / LTA rules. Challenge up to `reach` places above
  (3 by default, set per ladder in Avo); a win takes the place and everybody
  between steps down one; a loss changes nothing. Declining, letting a
  challenge lapse (a week, `Ladder::ANSWER_WITHIN`), calling off an agreed game
  as the defender, or not turning up hands the place over without a game. One
  open ladder challenge per player at a time; an agreed game nobody records
  stops holding them after a fortnight. Going away (up to 30 days, not while a
  challenge is open) keeps the place and blocks challenges. The ladder moves
  once per challenge (`challenges.ladder_settled_at`), under the ladder's row
  lock; a challenge is an ordinary `Challenge` with `ladder_id`, so the match
  moves ratings like any other.
- A ladder challenge carries no time; it is agreed after accepting. Its only
  deadline is the week to answer — otherwise a challenger could propose a time
  two minutes away and take the place when it lapsed (found in review,
  14 October).
- A block is respected — neither can challenge the other — but the place of
  a player who blocked *you* does not count against the reach: you climb past
  them. Blocking everybody below must not be a way to keep a place.
- **2026-12-16 (security audit)**: the places of players *you* blocked still
  count. They used not to, so blocking everybody above brought the top within
  reach (block, challenge, unblock). `User#ladder_passed_ids` is the one list,
  for the refusal and for the "can challenge" buttons.
- **Rejected**: ordering the ladder by rating. That is the leaderboard; a
  ladder is worth having because it rewards playing the person above you. And
  a refusal that costs nothing — then the top of a ladder sits on it, which is
  the first thing every club ladder's rules guard against.

## Chat

### Challenges are sorted by whose move it is, not by direction
- **Picked**: one list, ordered so that anything waiting on you comes first,
  with a line on each card saying what is expected — answer it, play it,
  record it, confirm it, or wait.
- **Rejected**: the incoming / outgoing tabs. Direction is not the question
  anybody has; "is there anything for me to do" is, and the tabs answered it
  only by accident — while hiding half the list to do so. A challenge you sent
  that now needs a result recorded lived under "outgoing", which is exactly
  where you would not look for a job of your own.
- The `role` filter on `GET /challenges` went with them rather than lingering
  as a parameter nothing calls.

### Open postings: "free then, there — who's in?"
- Decided 2026-10-13. A challenge starts from a person; most pickup tennis
  starts from a free evening and a court. `OpenGame` is that: a time, a place
  and a note — what the court costs, who pays, the surface — that anyone in the
  city can pick up.
- **A response is a challenge, not a new state machine.** Answering sends the
  author an ordinary `Challenge` prefilled with the time and the court, tagged
  with `open_game_id`. Accepting, recording, confirming, rating and sharing the
  phone all work as they already did, and the author picks from the challenges
  inbox they already read.
- **The author chooses, not the first to tap.** The feed shows each author's
  level, but only the author sees who answered. First-come would give the slot
  to whoever refreshes fastest and leave the author no way to say no without
  taking the posting down. Accepting one response fills the posting under a
  row lock and declines the rest, and those players are told so
  (`open_game_closed`) instead of watching their answer expire.
- **Nothing expires a posting.** It is listed while its time is ahead, which is
  a `WHERE` clause. No job, so nothing for `OverdueSweepJob` to catch; the
  responses are challenges and expire through `ChallengeExpiryJob` at the
  posting's time like any other.
- **The price is free text.** "Free", "we split it", "I pay", "8000 an hour"
  are all real answers, and a number field would hold only one of them. A
  structured field earns its place only when somebody wants to filter by it.
- **Limits**: three listed postings per player, two weeks ahead at most, and the
  city from the same canonical list the profile uses, so a feed filtered by city
  finds what was posted in it. Blocking hides postings both ways, as on the
  leaderboard.
- If the accepted responder cancels, the posting goes back up while its time is
  still ahead.

### Answering is accepting
- **Picked**: one inbox, no accept or decline. Anyone may write; the person
  written to answers or does not, and answering is what opens the conversation
  both ways. Facebook works this way — its "message requests" are a filtered
  inbox, not a button.
- **Rejected**: the LinkedIn-style accept/decline this replaced. It cost two
  tabs, two buttons, a waiting state and sixty-odd translated strings on a
  feature that supports the product rather than being it — and it never
  prevented an unwanted first message anyway, since the opening message was
  always allowed through.
- **Rejected**: removing the gate entirely. The leaderboard is a list of real
  people with names and districts, and it must not become a way to bury
  somebody in messages.
- **What survives, invisibly**: until you are answered, you get one message.
  That is the whole of the protection, it costs no interface, and it is what
  the old flow was actually for. `Conversation#can_send_message?` enforces it;
  the list endpoint answers it for every row at once so it stays one query.
- **`declined` is gone from the enum** rather than left unset. Somebody you
  want gone is blocked, which already closes the conversation for both of you.

### Action Cable, with the poll kept as a fallback
- Started as 3-second polling with `after_id`, and Action Cable was deferred
  until "the UX cost of a 3s lag becomes obvious". It became obvious: arranging
  a match is a back-and-forth, and every client had a timer firing twenty times
  a minute per open chat.
- **Picked**: `ConversationChannel`, streaming per conversation. `Message`
  broadcasts from an `after_create_commit`, so every path — controller,
  console, a future job — pushes without anyone remembering to.
- **The poll did not go away.** Each chat screen polls whenever the socket is
  not confirmed live, and stops the moment it is. Tunnels and proxies eat
  WebSockets, and a chat that silently stops updating is worse than one that
  polls. This is the whole reason adopting the socket is not a risk.
- **One broadcast, not one per reader.** `is_mine` depends on who is looking,
  so it is not in the payload — `Message#chat_payload` is the shape on the
  wire and each client decides from `sender_id`.
- **Auth is the same JWT**, in the query string, because a WebSocket cannot
  carry an Authorization header. `ApplicationCable::Connection` hands it to
  `Warden::JWTAuth::UserDecoder` — the same decoder every REST request uses —
  so signature, scope and the logout denylist are all checked in one place, and
  `token` is already in `config.filter_parameters`.
- **Rejected for mobile: `@rails/actioncable`.** It reaches for `document` to
  resolve the socket URL and to watch `visibilitychange`; React Native has
  neither. `mobile/lib/cable.ts` speaks the wire protocol directly and depends
  on nothing but the WebSocket RN already ships. The web client uses the
  package as normal.
- **A blank `Origin` is allowed.** That is a native client, not a browser.
  Origin checking exists to stop a page opening a socket on ambient cookies,
  and this socket authenticates on an explicit token no browser attaches by
  itself.

### A result: what the server checks (security audit, 2026-12-16)
- **Sets are stored from player1's (the challenger's) side**, which the
  standings, the recap and both cards already assumed. The forms do not say
  which column is whose, so a winner often typed their own games first; a
  score in which the declared winner lost more sets is turned around on save
  (`Match#orient_sets_to_winner`). An even count of sets (a retirement at one
  set all) stays as typed. **Rejected**: refusing such a score — it is nearly
  always the column mix-up, and old app builds cannot say which is which.
- One to five sets of 0–99 games, `score_data` at most 1 KB; `played_at` not in
  the future and not before the challenge was sent (a far-off date changed
  what a ladder counted).
- **Not changed**: a result auto-confirms after 48 hours of silence, and can be
  recorded before the agreed time — the dispute and its one correction remain
  the protection against a false score.

### The same pair moves each other's ratings at most three times a week
- **Picked**: `RatingRecalculator::MAX_RATED_PER_PAIR` (3) rated results of one
  pair within `PAIR_WINDOW` (7 days) of the game move ratings; the rest are
  recorded, count on the tables and the ladder, and carry
  `rating_outcome: "skipped_repeat"`. A second Telegram account beaten over and
  over, or a friend who agrees to lose, adds a few games' worth, not one a day.
- **Rejected**: discounting games against new accounts — Glicko-2 already
  weighs an uncertain opponent less, and every real newcomer would pay for it.

### A sweep under every scheduled job
- Three of the product's rules are deadlines held in the job queue (Redis
  until December 2026, Postgres since): a match
  auto-confirms after 48 hours, a dispute is written off after seven days, an
  unanswered challenge expires after up to two weeks. Whatever loses Redis —
  a restart on a plan that does not persist it, a flush, a worker that was down
  when the moment came, the switch from one queue to another — loses them,
  and **nothing errors**. The loop just
  stops.
- **Picked**: `OverdueSweepJob`, run hourly (a recurring task in
  `config/recurring.yml` since the move to Solid Queue), which finds anything
  past its deadline and hands it to the same three jobs. They already take a
  row lock and re-check their own deadline, so the sweep needed no new
  transition logic and cannot double-apply one.
- **Rejected**: making the sweep do the work itself. Two places that can
  confirm a match is two places to get the locking wrong.
- **Rejected**: sidekiq-cron. A gem and a second scheduler to keep alive, when
  the host already has cron and the task is one rake line.
- Keep it on a persistent plan too. It turns a lost job from invisible into an
  hour late.

### Errors go to Sentry, without personal data
- **Decided 2026-12-15** (STANDARDS §5 and §8 in `hokage-ops`; it was the
  deviation "no Sentry" in the table there).
- **Picked**: `sentry-ruby` + `sentry-rails` on the API and
  `@sentry/react-native` in the app, each switched on only by its DSN
  (`SENTRY_DSN`, `EXPO_PUBLIC_SENTRY_DSN`). Without one nothing is
  initialised and nothing leaves the machine. `send_default_pii` is off on
  both; on the API `SentryScrubber` also filters a query string the way the
  logs are filtered (`token`, `near`, `phone`) and drops a failed job's
  arguments. The release is the image's `SOURCE_COMMIT`. App source maps are
  uploaded by EAS builds that carry `SENTRY_ORG` / `SENTRY_PROJECT` /
  `SENTRY_AUTH_TOKEN` (`mobile/metro.config.js`).
- **Rejected**: self-hosted Sentry or GlitchTip on our server. Several
  hundred MB of RAM on a 3.7 GB machine for a beta's error stream; the
  standard says sentry.io.
- **Rejected**: sending the user id with each event. It would make a report
  quicker to follow up, but it ties a person to their stack traces in a
  service abroad; the request id and the time are enough to find them in our
  own logs.

### Avo 4 for the admin
- **Decided 2026-12-15** (STANDARDS §1 in `hokage-ops`: "Admin: Avo 4.x").
- **Picked**: `avo ~> 4.5`; Avo brings pagy 43, so the old `pagy ~> 8.6` pin
  (there only for Avo 3) is gone. Nothing in our resources or actions used an
  option Avo 4 removed (`main_panel`, `no_confirmation`, `cluster`,
  `branding`…), so the change is the gem and a few comments in the
  initializer. Basic auth in front (`AdminCredentials`) is unchanged.
- **Avo talks to avohq.io** once a day in production (its version, the
  host, the app name). `config.send_metadata = false` keeps it from adding
  counts of our resources and models. No personal data either way.
- **Rejected**: staying on Avo 3. It works, but the standard and the sibling
  apps move to 4, and its 3.x line only gets fixes.

## Privacy / safety

### Hardening after the static audit (2026-12-16)
- **Sign-in phishing**: the bot used to show any device text the starter sent,
  so a link sent to somebody else could say "your iPhone" or carry an
  instruction. Only the app's own two labels are taken as sent; anything else
  is read from the User-Agent in known words. The question now says to confirm
  only a press of one's own. Under a confirmed sign-in the bot offers "it was
  not me — sign out everywhere" (`User#revoke_sessions!`,
  `users.sessions_revoked_at`): JWTs issued before it fail
  (`JwtDenylist.jwt_revoked?`), cookie sessions from before it resolve to
  nobody (`config/initializers/session_revocation.rb`), push devices go.
  **Not yet**: number matching (the client shows two digits, the bot asks for
  them) — it needs an app release before it can be required.
- **CSRF**: a request carrying a signed-in cookie checks the CSRF token even
  with a Bearer header beside it; Devise would sign a bogus Bearer in by the
  cookie.
- **The phone is unique only once verified**: "already taken" said whose a
  number was and let anybody squat it. `PATCH /me` is limited per player.
- **Avo**: ten wrong passwords from one address in ten minutes close `/avo`
  to it for an hour (Rack::Attack Fail2Ban).
- **CORS**: production without `CORS_ORIGINS` allows no origin, not the
  development ones. **Hosts**: production with `APP_HOST` answers only that
  host (and `ALLOWED_HOSTS`), `/up` excepted.
- **A push token moves to another account only with the phone's secret**,
  handed out by its first registration and kept in the app's secure store.
- **A chat opens with its latest 200 messages** (`Conversation::HISTORY`), and
  a poll returns at most as many.

### The phone is shared on the profile, and nowhere else
- `show_phone_to_opponents` was a toggle nothing read — three clients let you
  turn it on and no endpoint ever returned a number. It now works, through
  exactly one door: `GET /players/:id`. The leaderboard, the invite card and
  every other payload still carry no phone at all, so there is one place to
  audit rather than five.
- **"Confirmed opponent" means a challenge the two of you accepted, or a match
  on record.** A pending challenge does not count: anyone may send one, and a
  number handed out on an unanswered challenge is a number handed to strangers.
- `PublicUserSerializer` keeps the phone behind an Alba trait that is off
  unless a caller asks by name, and `User#shares_phone_with?` is the only thing
  allowed to say yes. A block in either direction revokes it.

### Privacy is opt-out, with one exception
- Default-on: leaderboard listing, full name, city, district.
- Default-off: phone shared with confirmed opponents.
- **Picked** to keep the leaderboard discoverable (the network effect
  matters for an early product), while keeping phone share strictly
  opt-in (different sensitivity).

### Bidirectional blocking with leaderboard hide
- A blocks B → both directions: B doesn't see A in the leaderboard
  either, can't message, can't challenge. Matches Twitter/IG model.

### Reporting is separate from blocking, and silent
- Blocking protects the person who uses it and tells nobody else, so a
  player who keeps not turning up costs everyone a game and the operator
  never hears about it. A report changes nothing between the two players
  and reaches the operator: `Report` rows in Avo, plus a notification to
  every admin so the queue is visible without opening the admin.
- **The reported player is never told**, and `GET /reports` returns only
  your own — nobody can count the reports filed about them. Anything else
  turns a safety tool into a way to start a fight.
- **The form offers "block them too"**, checked by default. Reporting and
  blocking answer different questions — "somebody should know" and "make
  this stop" — and most people who ask the first also want the second.
- **One open report per pair** (a partial unique index), plus a cap of
  `Report::DAILY_LIMIT` in 24 hours. Mass-reporting a rival is the obvious
  abuse; the pair limit lifts once the operator settles the first one.
- **Rejected**: reporting into a specific match or chat thread. The reasons
  (`no_show`, `wrong_score`, harassment, …) already say which part of the
  loop broke, and the operator can read both from the player's page.

### Production refuses to boot without file storage
- Active Storage used to fall back to `:local` when the Cloudinary keys were
  missing, so a deploy worked before they were added. On a host that rebuilds
  its filesystem that fallback threw away every profile photo at the next
  release, silently. It now raises, the way Avo fails closed without
  credentials; `ALLOW_LOCAL_STORAGE=1` is the escape hatch for a host whose
  disk actually persists.

### An upload is checked before it becomes a blob
- `MeController` reads the file with Marcel and rejects anything that is not a
  JPEG / PNG / WebP / HEIC, or is over 5 MB, **before** attaching — so a
  refused upload never leaves a blob in storage. `User` validates the same
  rules again, because Avo's file field attaches straight to the record.
- **Rejected**: trusting the request's `Content-Type`. It is a header the
  uploader writes; a shell script named `me.png` used to be a valid avatar.

### Suspending and deleting are one "leaving", with two differences
- **Shared**: `User.find_for_jwt_authentication` resolves only active users, so
  every token, REST and socket, stops at once; `hidden_user_ids` includes gone
  users, so every list and every way to reach them closes with the block
  machinery that already exists; `OpenCommitments` takes postings down and
  calls off challenges in play, telling the other side.
- **Suspension** (Avo action, with a reason only the operator sees) keeps
  everything and is reversible. Signing in again answers "suspended" — only
  after the code is right, so nobody learns it about a number they do not hold.
- **Deletion** (`DELETE /me`, in both apps) keeps the row, since opponents'
  matches, ratings and chats point at it, and erases name, photo, bio, city,
  number and notifications; the player shows as "Удалённый игрок". The number
  is freed for a new account. Messages they sent stay in the other person's
  chat (Discourse's UserAnonymizer makes the same trade).
- **Not yet**: a data export (`GET /me/export`); add before a public launch.

## Process

### File-based routing on web (react-router-dom v7) and mobile (expo-router)
- **Picked**: file-based on mobile is the Expo default; we used react-
  router-dom on web. Web doesn't have file routing but the manual route
  table is small enough.

### `verbatimModuleSyntax` strict on web
- **Picked**: catches type-vs-value import bugs at typecheck time
  instead of at runtime.
- **Tradeoff**: occasionally annoying — every type-only import needs
  the `type` keyword.

### No tests yet (superseded)
- **Paid off in Sprint 7.** Specs now cover `RatingRecalculator`, the
  challenge / match / conversation state machines and the main endpoints,
  and CI runs them on every push. The entry stays so the order of events is
  readable.
