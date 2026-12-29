---
name: verify-screen
description: Run Duel's Rails site (public pages and the pages after sign-in) locally and look at a changed page in a headless browser, signed in as a real dev user, at phone and desktop width, in ru and kk; and check the Expo app (iOS and Android) builds and runs. Use after any change to a page in api/ or a screen in mobile/, before saying it is done.
---

# Verify a screen

CLAUDE.md says a screen change is run, not just compiled. This is how, without
a phone or a person clicking.

## 1. Start what the screen needs

```bash
# Postgres 16 on 5433 (see docs/development.md). Then:
cd api && bin/rails db:migrate && bin/rails tailwindcss:build && bin/rails server -p 3030 -b 127.0.0.1   # background
```

The site is `http://localhost:3030/`: the public pages (`/`, `/kk`,
`/i/<token>`, `/terms`) and, after sign-in, `/rating`, `/games`,
`/challenges`, `/chat`, `/me` and the rest (ADR 0002). Rebuild the CSS after
adding Tailwind classes, or they are not in the stylesheet yet.

The app (iOS and Android only): `cd mobile && npx expo start` and Expo Go or a
simulator. Where neither is at hand, `npx expo export --platform ios
--platform android --output-dir <scratch>` at least proves it bundles; say
that this is all that was checked.

## 2. Sign in without Telegram

The site signs in with the httpOnly session cookie. Without
`TELEGRAM_BOT_TOKEN` the sign-in button opens `/dev/telegram/<token>`, a page
that stands in for the bot (it waits a second for the token to arrive, then
offers a "pick a player" list and Confirm / Not me). In Playwright: open
`/login`, tick the consent (`input[type=checkbox]`), click
`[data-testid=login-telegram]`, then `[data-testid=login-open]`, catch the new
tab with `context.waitForEvent("page")`, reload it once,
`selectOption("select[name=user_id]", id)`, press the code the sign-in page shows
(`[data-testid=login-code]`; the stand-in offers it among two others), close it; the page
signs in by itself within two seconds.

Seed whatever the screen needs with real models and callbacks (a confirmed
match, a season, a posting) and say in the report what was seeded.

## 3. Look

A Playwright script outside the repo (Chromium headless shell): sign in as
above, go to the page, act, screenshot. The site's language before sign-in is
`/kk/login` or `?locale=kk`, then the browser's; after sign-in the profile's
`locale` wins — set it with `bin/rails runner` to see kk (and set it back).

- Widths: 390 px (phone: the tab bar) and 1280 px (desktop: the menu on the
  left, wide content), light and dark (`colorScheme` on the context), ru and kk.
- Check `document.documentElement.scrollWidth` equals the viewport at 390 px.
- Read the screenshots. Check the text, not just that something rendered:
  translations (ru and kk at least), names not declined wrongly ("с Дамир"),
  numbers that agree with the API.
- `data-turbo-confirm` dialogs: accept them with `page.on("dialog")`.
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
