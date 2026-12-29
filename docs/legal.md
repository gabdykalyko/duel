# Legal: terms, privacy, consent

Written 14 October 2026 without a lawyer. The texts describe what Duel actually
does with data; nothing here is legal advice. Read "Check with a lawyer" before
the store release or before Duel takes any money.

## What is in place

- **Terms of use and privacy policy** in ru / kk / en: `api/config/legal.yml`,
  served by `GET /legal/terms` and `GET /legal/privacy`, shown at `/terms` and
  `/privacy` on the web (public, linked from the footer) and at
  `/legal/terms`, `/legal/privacy` in the app (readable before signing in,
  linked from the sign-in screen and the profile).
- **Consent at sign-in.** "I am 18 or over and accept the terms of use and the
  privacy policy" must be ticked before Telegram is opened; `POST
  /auth/telegram` refuses without `accept_terms`. Asked at every sign-in, not
  only for new people — asking only new ones would tell anybody who has an
  account.
- **Proof of consent.** `users.terms_accepted_at` and `users.terms_version`.
- **New versions.** Changing `version` in `legal.yml` makes every player's
  `terms_current` false; both clients then show "We've updated the terms" and
  nothing else until they accept (`PATCH /me/terms`, which only takes the
  version that was shown).
- **Age 18+.** Stated in both documents and in the consent line. Teenagers
  would need a parent's consent; not built.
- **Deleting an account** in the app (Profile → Delete account) and, for
  people who cannot get in, by email — section 8 of the privacy policy. Google
  Play asks for a public web page for this: use `https://<web>/privacy`.

## Before going public

1. Set `LEGAL_OPERATOR` and `LEGAL_EMAIL` on the API. Until then the
   documents say "[operator not set]" in plain sight.
   - While Duel is free and in a closed alpha, the operator can be the
     developer as a private person: "Фамилия Имя Отчество". A separate mailbox
     for data requests is better than a personal one.
   - When money comes in (league fees, paid features), register as ИП through
     eGov (online, with an ЭЦП) and put the ИП's name and БИН/ИИН here — and
     bump `version`, since the operator changed.
   - ТОО only makes sense with partners or investors.
2. Move profile photos from Cloudinary to PS Cloud object storage (already
   planned with the deploy, `docs/deployment.md`). Then the privacy policy's
   sentence about a photo service outside Kazakhstan can go — and `version`
   goes up.
3. The stores:
   - **Apple**: privacy policy URL; App Privacy — Contact info (phone number),
     User content (photos, messages), Identifiers (user ID), Usage data,
     Coarse location (only when "Near me" is used, not stored, not linked to
     the user). No tracking.
   - **Google Play**: privacy policy URL; Data safety — the same list; data is
     encrypted in transit; users can request deletion (in app and by email);
     the account-deletion URL above. A new personal developer account must run
     a closed test (at the time of writing, 12 testers for 14 days) before
     production — check the current rule.
4. Reverse-proxy access logs off for the API, or without query strings: they
   would otherwise keep `near=` positions (`docs/deployment.md`).

## Open questions about where data is (30 December 2026)

Only the two sentences naming the country were corrected. These depend on it
and need the owner's (or a lawyer's) words, so they were left as they were:

- Section 5 asks consent to a cross-border transfer only for Telegram and the
  photo storage. With the database itself in Finland, everything crosses the
  border.
- Section 5 says the photo storage "may be located outside Kazakhstan". Where
  photos are kept now decides whether that stays.
- Section 1 cites the Law on personal data; whether a database abroad is
  allowed under it is not checked.

## Check with a lawyer (an hour is enough)

- The law: Закон РК «О персональных данных и их защите» № 94-V. That consent
  given by a ticked box at sign-in is enough; what the localisation rule
  requires, now that the database is on a server in Finland (the policy said
  Kazakhstan until 30 December 2026); what cross-border transfer
  (photo storage, WhatsApp / Telegram code delivery) needs; whether any
  registration or notification with the authorised body applies to a service
  this size; the breach-notification duty, if any.
- The Kazakh text of both documents.
- The liability section of the terms (games, injuries, money between players)
  — how far such a disclaimer holds under Kazakh law.
- Whether 18+ is right, or 16+ is possible without a parent's consent.
- Before taking money: a public offer (оферта) for paid features, refunds,
  and receipts.

## When the texts change

Edit `api/config/legal.yml` in all three languages (a spec checks they have
the same sections), bump `version` to the date, and add a line to "What's new".
