// Metro with Sentry's serializer, so release builds carry the debug ids that
// tie a crash's stack trace to its source map. Organization, project and auth
// token come from SENTRY_ORG / SENTRY_PROJECT / SENTRY_AUTH_TOKEN in the EAS
// build environment; without them builds work and simply upload nothing.
const { getSentryExpoConfig } = require("@sentry/react-native/metro")

module.exports = getSentryExpoConfig(__dirname)
