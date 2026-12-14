---
name: verify-screen
description: Run Duel's API (with its public pages) and the Expo app's web build locally and look at a changed screen or page in a headless browser, signed in as a real dev user, at phone and desktop width, in ru and kk. Use after any change to mobile/ or to a public page in api/ that shows up on a screen, before saying it is done.
---

# Verify a screen

CLAUDE.md says a screen change is run, not just compiled. This is how, without
a phone or a person clicking.

## 1. Start what the screen needs

```bash
# Postgres 16 on 5433 (see docs/development.md). Then:
cd api && bin/rails db:migrate && bin/rails server -p 3030 -b 127.0.0.1   # background
# The app's web build, the way the image serves it (/app on the API)
cd mobile && EXPO_PUBLIC_API_URL=/api npx expo export --platform web --output-dir <scratch>/app-dist
rm -rf ../api/public/app && cp -r <scratch>/app-dist ../api/public/app       # git-ignored
# restart the API: WebClient installs itself when public/app/index.html exists
```

Open `http://localhost:3030/app/...` for the app and `http://localhost:3030/`,
`/kk`, `/i/<token>`, `/terms` for the public pages. Same origin, so the
session cookie needs no CORS, and deep routes (`/app/players/12`) load
directly. Delete `api/public/app` afterwards, or development keeps serving
that build (and the API's `/api` prefix with it).

## 2. Sign in without Telegram

The web build has no token to set: it signs in with the httpOnly session
cookie. Without `TELEGRAM_BOT_TOKEN` the sign-in button opens
`/dev/telegram/<token>` on the API, a page that stands in for the bot (it
waits a second for the token to arrive, then offers a "pick a player" list
and Confirm / Not me). In Playwright: tick the consent (`[role=checkbox]`),
click `[data-testid=login-telegram]`, catch the new tab with
`context.waitForEvent("page")`, reload it once, `selectOption("select[name=user_id]", id)`,
press Confirm, close it; the app signs in by itself within two seconds.

Seed whatever the screen needs with real models and callbacks (a confirmed
match, a season, a posting) and say in the report what was seeded.

## 3. Look

A Playwright script outside the repo (Chromium headless shell): sign in as
above, go to the page, act, screenshot. The app's language before sign-in is
`?lng=kk` in the URL, then `duel.lang` in localStorage, then the browser's;
after sign-in the profile's `locale` wins — set it with `bin/rails runner` to
see kk.

- Widths: 390 px (phone) and 1280 px (desktop, where the app is a centred
  column), light and dark (`colorScheme` on the context), ru and kk.
- Check `document.documentElement.scrollWidth` equals the viewport at 390 px.
- Read the screenshots. Check the text, not just that something rendered:
  translations (ru and kk at least), names not declined wrongly ("с Дамир"),
  numbers that agree with the API.
- `window.confirm` dialogs: accept them with `page.on("dialog")`.
- Both sides of an interaction: the player who acted and the one who is told
  (their notification text, their card).

On WSL, the headless shell may need `libnspr4 libnss3 libasound2`; without
sudo, `apt-get download` them, unpack with `dpkg-deb -x` into a scratch
directory and put its `usr/lib/x86_64-linux-gnu` on `LD_LIBRARY_PATH`.

## 4. Report

Say which pages, which widths, which languages, as whom, and what was seeded.
If something could not be checked (iOS or Android, a native-only API such as
the share sheet, a messenger unfurling a link), say so instead of implying it
was.

Stop every server you started (by the PID on the port, not `pkill -f`, which
matches its own shell).
