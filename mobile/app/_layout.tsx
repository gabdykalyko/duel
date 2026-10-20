import { Stack, useRouter, useSegments } from "expo-router"
import { useEffect } from "react"
import { StatusBar } from "expo-status-bar"
import { AuthProvider, useAuth } from "../lib/auth"
import TermsGate from "../components/TermsGate"
import Unreachable from "../components/Unreachable"
import "../lib/i18n"

function AuthGate() {
  const { user, loading, unreachable } = useAuth()
  const segments = useSegments()
  const router = useRouter()

  useEffect(() => {
    // Signed in but offline: stay put; <Unreachable /> offers a retry.
    if (loading || unreachable) return
    const inAuthGroup = segments[0] === "(auth)"
    // The terms and privacy policy are readable before signing in.
    const isPublic = segments[0] === "legal"
    const onOnboarding = segments[0] === "onboarding" || segments[0] === "rating" || isPublic
    if (!user && !inAuthGroup && !isPublic) {
      router.replace("/(auth)/login")
    } else if (user && !user.onboarded_at && !onOnboarding) {
      // Neither answered nor skipped: this player has no starting point at all.
      router.replace("/onboarding")
    } else if (user && inAuthGroup) {
      router.replace("/(tabs)")
    }
  }, [user, loading, unreachable, segments, router])

  return null
}

export default function RootLayout() {
  return (
    <AuthProvider>
      <AuthGate />
      <TermsGate />
      <Unreachable />
      <StatusBar style="auto" />
      <Stack>
        <Stack.Screen name="(auth)" options={{ headerShown: false }} />
        <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
        <Stack.Screen name="onboarding" options={{ headerShown: false }} />
        <Stack.Screen name="rating" />
        <Stack.Screen name="legal/[id]" />
      </Stack>
    </AuthProvider>
  )
}
