import { Stack, usePathname, useRouter, useSegments } from "expo-router"
import type { Href } from "expo-router"
import { useEffect, useRef } from "react"
import { StatusBar } from "expo-status-bar"
import { useFonts } from "expo-font"
import { Platform } from "react-native"
import * as SplashScreen from "expo-splash-screen"
import { useTranslation } from "react-i18next"
import { DarkTheme, DefaultTheme, ThemeProvider } from "expo-router/react-navigation"
import { AuthProvider, useAuth } from "../lib/auth"
import TermsGate from "../components/TermsGate"
import Unreachable from "../components/Unreachable"
import { onPushTapped } from "../lib/push"
import { QueryClientProvider } from "@tanstack/react-query"
import { queryClient } from "../lib/client"
import "../lib/i18n"
import { withSentry } from "../lib/sentry"
import { fontFiles, fonts, useIsDark, usePalette } from "../lib/theme"

// The splash stays until the fonts are in: drawn in the system font first and
// swapped a moment later, the first screen came out with clipped text.
SplashScreen.preventAutoHideAsync().catch(() => {})

function AuthGate() {
  const { user, loading, unreachable } = useAuth()
  const segments = useSegments()
  const pathname = usePathname()
  const router = useRouter()
  // Where a signed-out visitor was going when they were sent to sign in — a
  // link to a player's page opens /players/12 — so signing in lands them
  // there instead of on the leaderboard.
  const pendingPath = useRef<string | null>(null)

  // A tap on a push opens what it is about.
  useEffect(() => onPushTapped((url) => router.push(url as Href)), [router])

  useEffect(() => {
    // Signed in but offline: stay put; <Unreachable /> offers a retry.
    if (loading || (unreachable && !user)) return
    const inAuthGroup = segments[0] === "(auth)"
    // The terms and privacy policy are readable before signing in.
    const isPublic = segments[0] === "legal"
    const onOnboarding = segments[0] === "onboarding" || segments[0] === "rating" || isPublic
    if (!user && !inAuthGroup && !isPublic) {
      if (pathname && pathname !== "/") pendingPath.current = pathname
      router.replace("/(auth)/login")
    } else if (user && !user.onboarded_at && !onOnboarding) {
      // Neither answered nor skipped: this player has no starting point at all.
      router.replace("/onboarding")
    } else if (user && inAuthGroup) {
      router.replace("/(tabs)")
    } else if (user && pendingPath.current && segments[0] === "(tabs)") {
      // Then the page they were after, on top of the tabs, so "back" from it
      // lands on the leaderboard rather than on the sign-in.
      const next = pendingPath.current
      pendingPath.current = null
      router.push(next as Href)
    }
  }, [user, loading, unreachable, segments, pathname, router])

  return null
}

function RootLayout() {
  const { t } = useTranslation()
  const colors = usePalette()
  const dark = useIsDark()
  // Inter and Unbounded ship with the app (assets/fonts, OFL). If they fail to
  // load, the system font stands in.
  const [fontsLoaded, fontsError] = useFonts(fontFiles)
  const ready = fontsLoaded || !!fontsError
  useEffect(() => {
    if (ready) SplashScreen.hideAsync().catch(() => {})
  }, [ready])
  const base = dark ? DarkTheme : DefaultTheme
  // The navigator's own surfaces — headers, tab bar, the space behind a
  // screen — in the same tokens as the screens.
  const theme = {
    ...base,
    dark,
    colors: { ...base.colors, primary: colors.hot, background: colors.bg, card: colors.tabbar, text: colors.text, border: colors.line, notification: colors.hot },
    // Weight is in the family name: a weight on a custom font makes Android
    // fall back to the system one.
    fonts: {
      ...base.fonts,
      regular: { fontFamily: fonts.regular, fontWeight: "normal" as const },
      medium: { fontFamily: fonts.medium, fontWeight: "normal" as const },
      bold: { fontFamily: fonts.bold, fontWeight: "normal" as const },
      heavy: { fontFamily: fonts.bold, fontWeight: "normal" as const },
    },
  }
  if (!ready) return null
  return (
    <ThemeProvider value={theme}>
      <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <AuthGate />
        <TermsGate />
        <Unreachable />
        <StatusBar style="auto" />
        <Stack>
          <Stack.Screen name="(auth)" options={{ headerShown: false }} />
          {/* The title is what the back button of a pushed screen says; without
              one iOS shows the group's name, "(tabs)". */}
          <Stack.Screen name="(tabs)" options={{ headerShown: false, title: t("common.back") }} />
          <Stack.Screen name="onboarding" options={{ headerShown: false }} />
          <Stack.Screen name="rating" />
          {/* An opaque header: with iOS's see-through one the thread, and the
              "no connection" bar over it, began under the clock. */}
          <Stack.Screen name="chat/[id]" options={{ headerTransparent: false }} />
          <Stack.Screen name="legal/[id]" />
          <Stack.Screen name="me" options={{ title: t("sections.profile"), headerLargeTitle: Platform.OS === "ios" }} />
        </Stack>
      </AuthProvider>
      </QueryClientProvider>
    </ThemeProvider>
  )
}

// Reports crashes to Sentry when EXPO_PUBLIC_SENTRY_DSN is set; otherwise the
// layout as it is.
export default withSentry(RootLayout)
