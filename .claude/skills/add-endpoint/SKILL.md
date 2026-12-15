---
name: add-endpoint
description: The end-to-end checklist for a new Duel API endpoint or feature that touches the API and both clients — migration, model, serializer, controller, specs, web and mobile clients, translations, docs. Use when adding or changing an endpoint.
---

# Add an endpoint, end to end

Duel has two clients on one API, and every rule lives in the API. A feature is
done when all of this is, not when the controller answers.

## API (`api/`)

1. **Migration** — `bin/rails g migration`; never edit `db/schema.rb` or a
   committed migration (a hook refuses both). Self-referential references take
   `foreign_key: { to_table: :users }`. Backfill in the same migration if old
   rows need a value.
2. **Model** — `enum ..., prefix: true`; validations with messages that exist
   in ru / kk / en (`config/locales/*.yml`, `activerecord.errors.messages`);
   a new attribute name under `activerecord.attributes`.
3. **Anything with a deadline** is a job scheduled for it **and** a branch in
   `OverdueSweepJob` that finds it if the job was lost.
4. **Serializer** — alba. Anything that shows a user goes through
   `PublicUserSerializer`; the phone only through `for_viewer`.
5. **Controller** — `before_action :authenticate_user!`; find records through
   the current user (`Challenge.involving(current_user).find`) so a stranger
   gets 404; anyone reaching another player checks
   `Conversation.allowed_between?` (blocks, suspended, deleted); a write a
   spammer would repeat gets `limit_per_player`. Responses wrap the entity:
   `{ thing: ... }`. Errors in words: `{ error: I18n.t(...) }` or
   `{ errors: record.errors.full_messages }`.
6. **Notifications** — a new `Notification` kind gets an `href` in
   `NotificationSerializer` and text in both clients.
7. **Avo** — a new resource needs `app/controllers/avo/<plural>_controller.rb`;
   `spec/requests/avo_spec.rb` opens every resource.
8. **Specs** — request specs over the real JWT (`auth_headers_for`), the
   refusal paths as well as the happy one, the message text not "Translation
   missing", and a constant query count for any list.
8a. **The contract** — a spec in `spec/openapi/` with a strict response
   schema, then `bin/openapi` (writes `swagger/openapi.yaml`) and, in
   `mobile/`, `npm run openapi` (writes `lib/api/schema.d.ts`). Commit both.

## Clients

9. **Calls** through the generated client: `$api.useQuery` /
   `$api.useMutation` from `mobile/lib/client.ts`, types from `Schemas`. No
   hand-written response type (one client for iOS and Android).
10. **Screens** in `mobile/app/` (iOS and Android); confirms go through
    `lib/confirm.ts`. **The site's page** for the same feature (the "both"
    rows of `docs/surfaces.md`): a `Site::` controller calling the same model
    method, a view in `app/views/site/`, `site.*.yml` for words the app does
    not have — in the same PR, or the PR links the task. A public page (no
    sign-in, found by search or a link) is Rails too: `PagesController`,
    `app/views/pages/`, `config/locales/pages.{ru,kk}.yml`.
11. **Translations** — every string through `t()` with a key in ru, kk and en;
    `node scripts/check-i18n.mjs` for each bundle. Names are not declined in
    templates: "соперник — {{name}}", not "игра с {{name}}".

## Before saying done

12. Run the checks in CLAUDE.md for every project touched, then the
    `verify-screen` skill for every screen touched.
13. **Docs** — a `docs/decisions.md` entry when something was chosen over an
    alternative, a line in the current sprint in `docs/roadmap.md`, and
    `.claude/rules/*.md` if an agent would trip over it next time.
