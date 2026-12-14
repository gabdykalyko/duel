---
name: verify-screen
description: Run Duel's API, web client and mobile web build locally and look at a changed screen in a headless browser, signed in as a real dev user, at phone and desktop width. Use after any change to web/ or mobile/ that shows up on a screen, before saying it is done.
---

# Verify a screen

CLAUDE.md says a screen change is run, not just compiled. This is how, without
a phone or a person clicking.

## 1. Start what the screen needs

```bash
# Postgres 16 on 5433 (see docs/development.md). Then:
cd api && bin/rails db:migrate && bin/rails server -p 3030 -b 127.0.0.1   # background
cd web && npm run dev                                                      # background, :5180
# Mobile: the app's web build, the way the image serves it (/app on the API)
cd mobile && EXPO_PUBLIC_API_URL=/api npx expo export --platform web --output-dir <scratch>/app-dist
rm -rf ../api/public/app && cp -r <scratch>/app-dist ../api/public/app       # git-ignored
# restart the API: WebClient installs itself when public/app/index.html exists
```

Open `http://localhost:3030/app/...`: same origin as the API, so the session
cookie needs no CORS, and deep routes (`/app/players/12`) load directly.
Delete `api/public/app` afterwards, or development keeps serving that build.

## 2. Sign in without Telegram

`web/` keeps the JWT in `localStorage` under `duel.token`. Mint one for a dev
user instead of going through the bot:

```bash
cd api && bin/rails runner 'puts Warden::JWTAuth::UserEncoder.new.call(User.find(ID), :user, nil).first' > <scratch>/token.txt
```

The Expo web build has no token to set: it signs in with the httpOnly session
cookie. Go through the sign-in once per browser context (below) — the dev
stand-in page has a "pick a player" list, so any dev user is two clicks.

To look at the sign-in itself: without `TELEGRAM_BOT_TOKEN` the button opens
`/dev/telegram/<token>` on the API, a page that stands in for the bot (it
waits a second for the token to arrive, then offers Confirm / Not me). In
Playwright, catch it with `context.waitForEvent("page")`.

Seed whatever the screen needs the same way (a confirmed match, a season, a
posting) — real models, real callbacks — and say in the report what was seeded.

## 3. Look

A Playwright script outside the repo (`npx --yes playwright@1.47.2`, Chromium
headless shell): open the base URL, set `localStorage` (`duel.token`; the web
client's language is `duel.lang`, or `?lng=kk` in the URL — not `i18nextLng`),
go to the page, act, screenshot. Without a language set, web follows the
browser's, which in a headless browser is English.

Port 8081 may belong to another project's Metro on this machine; that is one
more reason to look at the app through the API's `/app`.

- Widths: 390 px (phone) and 1280 px (desktop) for web; 390 px for mobile.
- Check `document.documentElement.scrollWidth` equals the viewport at 390 px.
- Read the screenshots. Check the text, not just that something rendered:
  translations (ru and kk at least), names not declined wrongly ("с Дамир"),
  numbers that agree between the two clients and with the API.
- `window.confirm` dialogs: accept them with `page.on("dialog")`.
- Both sides of an interaction: the player who acted and the one who is told
  (their notification text, their card).

On WSL, the headless shell may need `libnspr4 libnss3 libasound2`; without
sudo, `apt-get download` them, unpack with `dpkg-deb -x` into a scratch
directory and put its `usr/lib/x86_64-linux-gnu` on `LD_LIBRARY_PATH`.

## 4. Report

Say which pages, which widths, which languages, as whom, and what was seeded.
If something could not be checked (a native-only API such as the share sheet,
a messenger unfurling a link), say so instead of implying it was.

Stop every server you started (by the PID on the port, not `pkill -f`, which
matches its own shell).
