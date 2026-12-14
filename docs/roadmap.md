# Roadmap

Status as of 13 October 2026.

## Done

### Sprint 1 — Auth, profile, leaderboard
- Rails 8.1 API scaffold; Postgres on 5433
- Devise + devise-jwt; signup / login / logout / JWT denylist
- User model with profile fields, locale, photo
- Sport + Rating models (combined participation + Glicko-2 state)
- Tennis seeded with ru/kk/en translations
- i18n with priority resolution (param > user.locale > Accept-Language > default)
- ActiveStorage + Cloudinary (config-only; local disk in dev)
- /me, /me/photo, /sports endpoints
- Avo admin at /avo with HTTP basic auth

### Sprint 2 — Challenges, matches, ratings
- Challenge model + state machine (pending → accepted → played)
- Match model with sport-specific score_data jsonb
- Match reporting + 48h auto-confirm + dispute
- Glicko-2 rating recalc service + ActiveJob wiring
- Public leaderboard with sport / city / level filters

### Sprint 3 — Chat
- Conversation + Message models
- REST endpoints + polling-based UI on web and mobile
- Unread counts, mark-as-read, message-first request flow

### Sprint 4 — Safety + research-driven changes
- Block model + bidirectional filtering in leaderboard / messaging /
  challenges
- Privacy toggles (show_in_leaderboard, show_full_name, show_city,
  show_district, show_phone_to_opponents)
- +400 mu rating-gap cap in RatingRecalculator
- Conversation request → accept / decline UI
- Research on UTR / DUPR / Playtomic informed all of the above

### Sprint 5 — Mobile parity
- Expo SDK 54 scaffold with expo-router
- Auth, leaderboard, player profile, challenges, chat, me, privacy,
  language switcher all on mobile
- Photo upload via expo-image-picker (cross-platform)
- CORS opened for dev origins; tunnel hostnames whitelisted for phone
  testing via Expo Go

### Sprint 6 — Notifications
- `Notification` table + bell icon on web and mobile
- New challenge / chat request / match reported, confirmed, disputed
- GitHub Actions CI across all three projects

### Sprint 7 — Test coverage and the bugs it found
- RSpec on `RatingRecalculator`, the challenge / match / conversation
  state machines, and the match, leaderboard and chat endpoints
- Two request specs pin a constant query count, so the leaderboard and
  the inbox cannot slide back into an N+1
- Fixed: JWT signed with a nil secret wherever `master.key` is absent
- Fixed: every custom validation message rendered as "Translation
  missing" in all three languages
- Fixed: the +400 cap left ratings frozen with no signal to the client
- Fixed: `score_data` accepted a match with no score at all
- Bundler and npm audit backlogs cleared; audits now run in CI

### Sprint 8 — Integrity pass
- Rating recalculation is idempotent and row-locked: a confirm racing the
  48h auto-confirm no longer double-counts a match
- A block now closes an existing conversation, not just new ones
- Matches carry `challenge_id` and `reporter_id`, so a rematch no longer
  attaches itself to earlier challenges between the same pair and the
  reporter is no longer offered Confirm / Dispute they cannot use
- Avo fails closed without `AVO_USERNAME` / `AVO_PASSWORD` outside dev

### Sprint 9 — No dead ends in the loop
- `GET /players/:id`, so a profile no longer has to be found inside the
  first 100 leaderboard rows; a player below that, or one who opted out of
  the leaderboard, was permanently stuck on a loading screen
- Challenges carry a time and a court instead of burying both in the
  message, and an unanswered one expires on its own
- Mobile can see and answer an incoming chat request, and has a
  notifications tab
- Challenge statuses read in ru / kk / en rather than as the raw enum

### Sprint 10 — Ratings that admit what they don't know
- No score before five confirmed matches: the API withholds it and every
  client shows `NR` with how many matches are left
- Calibrated players hold the ranked list; provisional ones sit under it
  with no rank, so a flattering self-assessment buys no standing
- `confidence` (low / medium / high) derived from the rating deviation
- `PATCH /me/level` seeds a starting rating from a self-assessment, and
  refuses once real results exist
- Verified that Glicko-2 already damps an uncertain opponent's influence,
  so no custom weighting was needed

### Sprint 11 — Onboarding, and an answer to "how does this work?"
- Three questions about how you play, scored server-side in `SelfAssessment`
  so both clients agree, mapped to a starting band
- A "how the rating works" page in ru / kk / en on web and mobile — the first
  place the product explains NR, the +400 cap and why early matches swing
- The wizard ends on "find an opponent", and `onboarded_at` means a player is
  asked exactly once whether they answer or skip

### Sprint 12 — Disputes that settle
- One correction for the reporter, then the 48h clock restarts
- A second dispute, or seven days of silence, voids the match: nobody's
  rating moves and the challenge is freed to be recorded again
- `MatchAutoConfirmJob` refuses to fire before its own clock, so the job
  left over from before a correction cannot confirm the new one early

### Sprint 13 — A door, and a way to knock on it
- `/players` and `/players/:id` require an account
- Every player carries an invite token; `GET /i/:token` serves that one card
  publicly, so a shared link still works without opening the community
- A signed-out visitor lands on the pitch: what Duel does, a preview built
  from invented local players, and a link to how the rating works
- A hidden surname now reads as "Айгуль С." rather than a bare first name

### Sprint 14 — The phone number is the account
- One screen for signing up and signing in: number, channel, six-digit code
- Passwords gone entirely, along with reset, remember-me and the six-character
  minimum the audit complained about
- Codes delivered over SMS, WhatsApp or Telegram through a pluggable adapter;
  development prints them to the log. **Telegram Gateway is wired and verified
  on real numbers** — `TELEGRAM_GATEWAY_TOKEN` is all a deployment needs, and
  `available_channels` then offers Telegram only, because that is the one it
  can actually send over
- rack-attack throttling in front of a per-number ceiling held in the database
- The onboarding wizard now opens by asking the player's name, since a
  phone-only signup collects none

### Sprint 15 — No dead ends on a phone
- A back arrow everywhere on mobile, the chat scrolled to the newest message,
  and the keyboard raised only when there is nothing left to read
- A player's profile opens from the whole row, from a challenge card and from
  a chat, not only from their name
- Challenges sort by whose move it is, so the inbox reads as a to-do list
- The date, the time and the city are real controls on both clients — a
  calendar and a list of half-hour slots instead of a native field that renders
  differently in every browser

### Sprint 16 — Somebody should know
- `Report`: a reason, an optional description, and a status the operator moves
  through in Avo. The reported player is never told, and cannot count the
  reports filed about them
- "Block them too" is one checkbox on the same form, checked by default
- One open report per pair and a daily cap, so mass-reporting a rival is not
  the cheap move
- Every admin gets a notification, so the queue is visible without opening Avo
- The rules page stops asking people to write to the operator by hand

### Sprint 17 — Promises the app was not keeping
- `show_phone_to_opponents` finally does something: the profile of a player you
  agreed to play shows their number, if they left the toggle on. Nothing else
  in the API ever carries a phone
- A photo upload is read with Marcel and refused unless it is a JPEG, PNG, WebP
  or HEIC under 5 MB — checked before a blob is created, and again on the model
  for the ways in that skip the controller
- Production raises rather than falling back to disk storage that a redeploy
  throws away
- All three READMEs say what the project is instead of what the generator was

### Sprint 18 — Messages arrive when they are sent
- `ConversationChannel` over Action Cable: a message is broadcast from the
  model, so every way of creating one pushes it
- The three-second poll is still there, and runs whenever the socket is not
  confirmed live — a tunnel that eats WebSockets degrades to what the app did
  before instead of going quiet
- The socket authenticates on the same JWT as everything else, through the same
  decoder, so logging out closes the door
- Mobile speaks the wire protocol directly: `@rails/actioncable` needs a
  `document` and React Native has none

### Sprint 19 — What happens when the gateway says no
- A refused delivery is an answer now, not a 500. Telegram Gateway reaches only
  numbers that hold a Telegram account, so somebody signing up without one is
  the ordinary case, and they are told that rather than left staring at an
  empty code field
- The refused attempt is given back: five numbers Telegram could not reach used
  to spend the hourly ceiling and then answer "too many codes" to a person who
  never got one
- `OtpDelivery::DeliveryFailed` is one name for every way a send can fail — a
  refusal, a timeout, a connection nobody answered — so callers do not have to
  know which provider is wired

### Sprint 20 — Somewhere to put it
- `render.yaml`, `web/vercel.json` and `mobile/eas.json`, plus
  [docs/deployment.md](deployment.md): what every secret is for and what breaks
  without it
- `OverdueSweepJob` and `bin/rails duel:sweep` — the floor under the three
  deadlines that live in Redis. A free key-value store does not survive a
  restart, and a lost scheduled job is silent: the match simply never confirms
- The worker is documented as not optional, because without it nothing in the
  product's timing happens at all
- The phone app is called Duel rather than `mobile`, and has a bundle id — the
  one thing that cannot be changed after the first store submission

### Sprint 21 — Who's free
- A player posts a time, a court and a note — what the court costs, who pays,
  the surface — and anyone in the city can answer it. Web page and mobile tab,
  in ru / kk / en
- Answering sends the author an ordinary challenge for that time and place, so
  the whole match loop applies unchanged. The author picks one; the others are
  told the game is taken
- A posting needs no timer: it is listed while its time is ahead
- Three listed postings per player, two weeks ahead at most; blocked players do
  not see each other's
- The date and time controls are one component on each client now, shared by
  the challenge form and the posting form
- Mobile keeps notifications behind a bell in the header, as web does: six tabs
  left no room for a label. The buttons of the match loop on mobile — accept,
  report, confirm, dispute — were English in every language and now are not

### Sprint 22 — What cannot be fixed later
- **The rating engine was on the wrong scale.** The glicko2 gem takes Glicko-2's
  internal units and was handed 1500 and 350 as they are, since Sprint 2: one
  win at RD 90 moved 145 points instead of about 30. Fixed and pinned to
  Glickman's numbers; the "first win moves you 200+" copy now says about 170
- Every match keeps both ratings before and after; players see "+22" / "−22"
  once their score is public
- A rating left alone grows less certain (RD 60 → about 110 over a year away),
  the way Glicko-2 intends; `last_rated_at` backfilled from confirmed matches
- The operator can suspend a player from Avo, with a reason: every token stops,
  the player leaves every list, postings come down, challenges in play are
  called off with a notice to the other side
- A player can delete their account from web and mobile: name, photo, number
  and profile are erased, the row stays for opponents' history as
  "Удалённый игрок", and the number can sign up again
- Mobile's confirm dialogs did nothing on the web build (withdraw a posting,
  block); they use the browser's confirm there now. Web's match line read
  "Ерлан Касымов кто выиграл" and now reads "Победа: Ерлан Касымов"

### Sprint 23 — Who turns up
- Reminders before an agreed game, a day and two hours ahead (in-app until
  push lands); scheduled on accept and caught by the sweep if lost; never
  "tomorrow" on the day
- "I'll be there" from each side, and the other is told
- "They didn't come" for the player who did, within a week of the time; the
  absent player is told and can report it
- Either player can call off an agreed game; inside the last day it counts as a
  missed game, and the app says so before you confirm
- Profiles show turn-up ("Явка: 14 из 15") and rating reliability (%); lists
  and profiles mark an even match, and a profile gives your chance to win
  when both scores are public
- A posting can name a level range; the feed says when it is not your level
- Notifications for a corrected or voided match now open the games page

### Sprint 24 — A league
- Seasons in Avo: create, "Разбить на дивизионы" by rating, "Запустить сезон"
  (one agreed game per pair, everyone notified), closing on its own 72 hours
  after the last day (or early from Avo) with places fixed and announced
- Sign-up, tables and final places on web (`/league`, in the menu) and mobile
  (a banner on top of Games, then a league screen)
- Any agreed game can be given a time and court, or moved; both are asked to
  confirm again and reminders start over
- Avo's open-postings page never opened (no controller); a spec now opens every
  Avo resource

### Sprint 25 — Results people can send
- "Поделиться" on a confirmed match, on web (WhatsApp, Telegram, copy link)
  and mobile (WhatsApp, Telegram, the system sheet): a link that both
  messengers unfurl into a picture of the result, in the sharer's language,
  with their rating change, opening their invite card
- A score now reads from the winner's side next to "Победа: …"; it used to be
  from player 1's, so a winner could appear to have lost 3-6 2-6
- A link to the web app can carry `?lng=kk` and opens in that language

### Sprint 26 — Before launch
- Per-player limits on messages, challenges, new conversations, postings,
  responses and share links, answered "Слишком часто" in three languages
- Sign-in codes: a growing wait between codes to one number (the answer says
  how long) and a daily ceiling for all codes that pauses sending and logs it
- A failed code delivery no longer writes the whole number to the log
- Jobs retry a deadlock instead of failing once
- For agents: a hook that refuses edits to `schema.rb`, committed migrations,
  keys and `.env`; an allowlist for tests, linters and read-only git; skills
  for adding an endpoint end to end and for verifying a screen in a browser

### Sprint 27 — The phone app on the current Expo SDK
- SDK 54 → 55 → 56 → 57, one commit each: React Native 0.86, React 19.2,
  expo-router 57, TypeScript 6; `expo-doctor` 21/21, so the app opens in the
  Expo Go that the stores ship again
- The new architecture and edge-to-edge are no longer options (SDK 55); the
  React Navigation packages are gone (SDK 56)
- A race the stricter lint rules exposed: screens fetched before the stored
  token was read, so the inbox came up empty on launch. Every request now
  waits for that one read

### Sprint 28 — Write to the developer
- "Написать разработчику" in the profile on both apps and in the web footer:
  a conversation with the developer's account, opened at once, greeted in the
  player's language, marked "Разработчик Duel"; `SUPPORT_USER_ID` or the first
  admin
- A message could show twice in a chat: the socket's copy often arrives before
  the sender's own POST answers, and only the socket path checked for a
  duplicate. Every path now merges by id, on web and mobile
- "Что нового": `api/config/changelog.yml`, written by hand per release in
  ru / kk / en, shown on web (footer) and mobile (profile) in the interface's
  language, with a dot until the newest entry has been opened on that device
- "Вопросы и ответы": `api/config/faq.yml`, ten questions in ru / kk / en about
  what is not obvious (calibration, the gap cap, disputes, reliability,
  turn-up, the phone, the league, blocking, deleting, price), on web (footer)
  and mobile (profile), ending in "Didn't find it? Write to the developer"
- Empty pages say what to do next, in a voice: "Пока никто не свободен. Будьте
  первым — корт сам себя не забронирует", on both clients in three languages;
  on mobile they no longer run to the screen's edges
- Small rituals: a note at the first match, the end of calibration (with the
  score that is now public), the tenth match, a first win over someone 150+
  points stronger (only between calibrated ratings) and a return after 30+
  days; each once per player, from `Milestones` after a rating moves
- News from the courts: an announcement written in Avo (ru, optional kk / en,
  optional city and in-app link), sent with "Отправить" as one notification
  per player in their language; never two within a week
- "Ваш 2026 в Duel" on the profile, both apps: matches, wins and losses, the
  rating's move over the year (once it is public), courts, the opponent met
  most, the longest match and the best win over someone stronger; it can be
  sent to WhatsApp or Telegram as a card with the sharer's own numbers only

### Sprint 29 — From the research, continued
- A bench for "Кто свободен": responses declined because the author took
  somebody else are told, once, when the slot frees up again — no automatic
  promotion, since being free on Monday says nothing about Thursday
- "Сыграли бы с этим соперником ещё раз?" after a confirmed match (Hinge's
  "We met"): private to the one answering, changeable, and a no keeps that
  player's postings out of their own feed; next to it, a pointer to reporting
- «Завсегдатай корта» (Strava's Local Legends): challenges link to the listed
  court their place names (old ones backfilled), and whoever played the most
  confirmed matches on a court in 90 days — three at least — carries it on
  their profile and is told once
- Club ladders (ClubSpark / LTA): created in Avo (optionally sorted by rating
  once), joined from the league page; challenge up to three places up, a win
  takes the place, a refusal or a week's silence gives it up, going away keeps
  it; both clients, notifications for both sides of a move
- A league season in numbers: on the season's card, the place (final once it
  is over), the record, the rating change, the longest match and the best win
  — from that season's matches in the player's division; shared to WhatsApp
  and Telegram as a card once the season has finished
- Weekend arena (Lichess's arena on courts): created in Avo with a host;
  players check in, the queue pairs the longest wait with the closest rating
  as courts free up, the host enters scores (rated, final) and closes it; a
  live table with a streak bonus, both clients, closed by the sweep if
  forgotten. Needs a real afternoon with real people to tune
- Friendly games: "On the rating" on a challenge and on a posting, on by
  default and fixed once sent; a friendly is recorded and confirmed but moves
  no rating, and both clients say so on the card and the match
- "Who's free" filters for "I want to play tonight": when (next 3 hours /
  today / tomorrow / week), near me (distance to the court, nearest first;
  the position is sent once and never kept), courts, my level — any
  together, remembered on the device; `expo-location` in the app. Courts need
  coordinates in Avo to be measured
- Terms of use and privacy policy (ru / kk / en, `docs/legal.md`): public
  pages on both clients, consent ticked at every sign-in and recorded with its
  version, a gate when the version changes; 18+
- Levels are NTRP (2.0–5.5), as Almaty's tournaments announce them: named at
  onboarding (or worked out from three questions), "≈ NTRP 3.5" beside a
  calibrated rating, NTRP ranges on postings and in the leaderboard filter;
  proper plurals for match counts. The rating itself is shown on the NTRP
  scale with two decimals ("3.62", "+0.04"); the 1500-style number is gone
  from every screen, card and text
- "My courts": follow up to ten courts on the profile and hear when somebody
  posts a game there — filtered by blocks, "not again" and level, three a day

## Up next (in roughly this order)

1. **Actually deploy it** — on PS Cloud with Coolify, next to `dentistry`,
   rather than the Render / Vercel blueprints, which were never applied (see
   [decisions.md](decisions.md#hosting-one-server-in-kazakhstan-shared-with-dentistry)).
   Comes with moving photos from Cloudinary to PS Cloud's object storage and
   serving the web client from the same server. **In progress (14 December
   2026)**: the image and the Coolify setup are in the repo (`Dockerfile`,
   `docker-compose.yaml`, [DEPLOY.md](../DEPLOY.md)) for `duel.hokage.dev`
   on the `hokage` server; the web client is served from the same image.
   Photos sit on a Docker volume until the object storage lands.
2. **Move the phone app to the current Expo SDK** — done: on SDK 58 since
   29 October 2026, the day the store's Expo Go on the user's phone showed
   58 (a first try on 19 October, when only npm had it, was reverted). Next
   time: check Expo Go's settings on a real phone first, then `expo install
   --fix`, a freshly resolved lock (the old one ERESOLVEs over an optional
   peer), Node 22.13+.
3. **Real-phone testing flow polished** — cloudflared tunnel for the
   API + Expo `--tunnel` for Metro, all documented (done partially in
   `docs/development.md`).

4. **What to take from others** — the order proposed in
   [the 13 October research](research-2026-10-13.md) is done in code
   (Sprints 22–29): the league, the bench, "would you play them again?", the
   court regular, club ladders, season recaps and the weekend arena. What is
   left needs people, not code: a first league season with two or three
   coaches, a first club ladder, a first arena on a real afternoon — and push
   and Sentry with the deploy (`arena_paired` is the first push to send).

5. **Before launch, in code** — done (Sprint 26): per-player limits, codes
   that cannot be pumped, deadlock retries, and the agent setup (a guard hook,
   an allowlist of safe commands, `add-endpoint` and `verify-screen` skills).

## Character — not a priority, but the point of difference

Most sports apps read like a form. Duel is small, local and made by one person,
and can sound like it. Ideas to pick from, roughly cheapest first:

- **Write to the developer** — done (Sprint 28). A conversation with the person who makes Duel,
  from the profile and the help pages. The chat already exists; this is a
  well-known account on the other end and a button. Answers in hours, not a
  ticket number.
- **What's new** — done (Sprint 28). A changelog in plain words ("Now you can share a result to
  WhatsApp"), one entry per release, with a dot on the menu until read. Written
  by hand, kept in the repo next to the code that shipped it.
- **Questions and answers** — done (Sprint 28), seeded with ten questions about
  what Duel does differently; grow it from the questions people actually ask in that chat,
  answered once, in ru / kk / en: why the rating jumped, what NR means, how a
  league season works, what happens to a no-show.
- **News from the courts** — done (Sprint 28) — a short note when something happens: a season
  opens, a new court is in the directory, a tournament in town. Sent from Avo as
  an in-app notification, never more than one a week.
- **Your season in numbers** — done: the year (Sprint 28) and each league season (Sprint 29), both with a share card — matches,
  courts, the opponent you played most, the longest match, the biggest upset.
  Made to be shared, like the match card.
- **Empty pages with a voice** — done (Sprint 28) — "Nobody's free yet. Be the first — the court
  won't book itself" instead of "No results".
- **Small rituals** — done (Sprint 28) — a note on the first match, the tenth, the first win over a
  higher-rated player; a "welcome back" after a month away.

## Known gaps, not yet scheduled

Surfaced by [the 30 August audit](audit-2026-08-30.md); real, but none of
them block a closed alpha.

- No star ratings or reviews. Deliberate: on 30-50 players the sample is
  meaningless and retaliation for a loss is likely. If it is ever built, rate
  reliability — turned up on time, recorded the score honestly — rather than
  the person.

## Considered but not building yet

- **Independent dual-reporting** of match scores (DUPR-style) — too
  much friction for casual play.
- **Peer rating after match** ("lower / correct / higher" Playtomic
  pattern) — powerful, more UI work; deferred.
- **Margin-of-victory weighting** for ratings — Glicko-2 is win/loss
  only; DUPR weights margin. Could add as a multiplier later.

## Won't build

- **Court booking integration** — needs partnerships with Almaty courts.
  Out of scope until the social layer has traction.
- **Tournaments and brackets** — different product. If users ask for
  it, build it then.
