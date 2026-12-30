# What lives where: the site and the app

Copy of the Duel section of
[`hokage-ops/docs/surfaces.md`](https://github.com/gabdykalyko/hokage-ops/blob/main/docs/surfaces.md)
(ADR 0002, accepted 15.12.2026). The site on Rails is the whole product; the
Expo app for iOS and Android is its phone client. If what lives where
changes, change the file in `hokage-ops` first, then this copy.

**The rule for a PR**: a change to a feature in the "both" rows changes the
site and the app together, or links the task for the other side.

Played several times a week, from a phone, at the court. The app is the main
client; the site is the full product for whoever came by a link or sits at a
computer.

| Feature | Site | App |
|---|---|---|
| Sign in with Telegram, onboarding (NTRP level), accepting the terms | ✅ | ✅ |
| Rating: podium, table, filters by city and level, newcomers | ✅ | ✅ |
| Ladder: join, challenge, pause, leave | ✅ | ✅ |
| League: seasons, join, leave, season recap and its share card | ✅ | ✅ |
| Who's free (open games): post, respond, withdraw | ✅ | ✅ |
| Challenge a player: create, accept, decline, cancel, time, "I'm coming", no-show | ✅ | ✅ |
| Matches: score, confirm, dispute, correct, feedback on the opponent, share | ✅ | ✅ |
| Arenas (a tournament at the court): check in, start, results, pause a player | ✅ | ✅ |
| Courts: list, "my courts" (follow for new games), "near me" | ✅ | ✅ |
| A player's card, the invite link `/i/:token` | ✅ | ✅ |
| Chats: list, conversation, read | ✅ | ✅ |
| Notifications: feed and counter | ✅ | ✅ |
| Profile: photo, name, district, privacy (what others see), language | ✅ | ✅ |
| Year in numbers and its share card | ✅ | ✅ |
| Report, block, support (a chat with the developer) | ✅ | ✅ (App Store 1.2) |
| Deleting the account | ✅ | ✅ (App Store 5.1.1(v)) |
| FAQ, "What's new" | ✅ | ✅ (short, help at the court) |
| Push on a challenge, an answer, a message, a match | Telegram bot | ✅ push |
| Haptics, the system share sheet, the phone's location | — | ✅ |

Site only:

- **The landing and the public share pages** (`/`, `/s/:token`,
  `/s/y/:token`): pages for search and for previews in messengers; the app
  does not need them (App Store 4.2.2).
- **Terms and privacy**: opened from the app as a page of the site, one
  version of the text.
- **The Avo admin** (moderating reports, arenas, league seasons, courts,
  announcements): a staff tool at a computer, not a player's flow.

## Where each one is

| Feature | Site (Rails, `api/`) | App (Expo, `mobile/`) |
|---|---|---|
| Sign in, terms, onboarding | `/login` (`/kk/login`), `/terms/accept`, `/onboarding` ✅ | `app/(auth)/login.tsx`, `components/TermsGate.tsx`, `app/onboarding.tsx` |
| Rating, ladder, league | `/rating` (`/rating/how`), `/ladders`, `/league` ✅ | `app/(tabs)/(home)/index.tsx`, `app/rating.tsx`, `components/Ladders.tsx`, `app/league.tsx` |
| Who's free, courts | `/games`, `/games/new` ✅ (following courts: `/me`) | `app/(tabs)/games/index.tsx`, `app/games/new.tsx`, `components/MyCourts.tsx` |
| Challenges, matches | `/challenges` ✅ (a result is on its game's card; `/challenges/:id` opens that card) | `app/(tabs)/challenges/index.tsx`, `components/ChallengeOptions.tsx` |
| Arenas | `/arenas/:id` ✅ (the list on `/league`, as in the app) | `app/arenas/[id].tsx`, `components/Arenas.tsx` |
| Player's card | `/players/:id` ✅ (challenge, message, block, report), `/i/:token` | `app/players/[id].tsx`, `app/i/[token].tsx` |
| Chats | `/chat`, `/chat/:id` ✅ (live over Turbo Streams, the poll when the socket is down) | `app/(tabs)/chat.tsx`, `app/chat/[id].tsx` |
| Notifications | `/notifications` ✅ | `app/notifications.tsx` |
| Profile, year, support, deletion | `/me` ✅ (and the players you blocked, to unblock) | `app/me.tsx` |
| FAQ, What's new | `/faq`, `/whats-new` ✅ | `app/faq.tsx`, `app/whats-new.tsx` |

✅ marks a page that is on the site: all of them now, and the old web build's
`/app/...` addresses redirect to these pages (`AppRedirectsController`).
The site's column fills in as the pages land (`docs/decisions.md`, "The whole
site is Rails, the app is iOS and Android").
