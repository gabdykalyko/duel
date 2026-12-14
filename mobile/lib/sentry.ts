import * as Sentry from "@sentry/react-native"

// Crash and error reports, only when EXPO_PUBLIC_SENTRY_DSN is set (STANDARDS
// §8): a development run, Expo Go and a build without it send nothing. No
// default PII — players' data stays in the country (STANDARDS §4), and a crash
// report needs the stack, not who was holding the phone. Source maps are
// uploaded by EAS builds that carry SENTRY_ORG / SENTRY_PROJECT /
// SENTRY_AUTH_TOKEN (metro.config.js); without them builds still work.
const dsn = process.env.EXPO_PUBLIC_SENTRY_DSN

if (dsn) {
  Sentry.init({
    dsn,
    sendDefaultPii: false,
    environment: __DEV__ ? "development" : "production",
  })
}

export const withSentry = <T,>(component: T): T => (dsn ? (Sentry.wrap(component as never) as T) : component)
