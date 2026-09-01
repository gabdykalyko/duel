# mobile — Duel's Expo app

Expo SDK 54 + React Native 0.81 + expo-router, talking to the Rails API in
`../api`. Runs on iOS, Android and the web target.

## Running it

```bash
npm install
npx expo start     # Metro on http://localhost:8081
```

Press `i` / `a` for a simulator, `w` for the web target, or scan the QR with
Expo Go. The API base URL comes from `EXPO_PUBLIC_API_BASE`, defaulting to
`http://localhost:3030`.

**On WSL2 with a real phone**, Expo Go cannot reach either Metro or the API
over the local network. Run both through cloudflared (or ngrok) — the tunnel
hostnames are whitelisted in `api/config/environments/development.rb`, and the
setup is written down in [../docs/development.md](../docs/development.md).

## Checks

```bash
npx tsc --noEmit
npx eslint .
```

## The shape of it

| Concern | Where |
| --- | --- |
| Screens | `app/**` — file-based routing, `app/(tabs)/` is the tab bar |
| API client and every response type | `lib/api.ts` |
| Auth, JWT in expo-secure-store | `lib/auth.tsx` |
| Translations, ru / kk / en in one file | `lib/i18n.ts` |

The JWT lives in **SecureStore**, not AsyncStorage. Keep it that way.

Styles are `StyleSheet.create` per screen — there is no shared kit here yet,
so a new screen copies the card, button and input styles from a neighbour.
