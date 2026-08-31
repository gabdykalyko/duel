import { Stack, useRouter, useSegments } from "expo-router"
import { useEffect } from "react"
import { StatusBar } from "expo-status-bar"
import { AuthProvider, useAuth } from "../lib/auth"
import "../lib/i18n"

function AuthGate() {
  const { user, loading } = useAuth()
  const segments = useSegments()
  const router = useRouter()

  useEffect(() => {
    if (loading) return
    const inAuthGroup = segments[0] === "(auth)"
    const onOnboarding = segments[0] === "onboarding" || segments[0] === "rating"
    if (!user && !inAuthGroup) {
      router.replace("/(auth)/login")
    } else if (user && !user.onboarded_at && !onOnboarding) {
      // Neither answered nor skipped: this player has no starting point at all.
      router.replace("/onboarding")
    } else if (user && inAuthGroup) {
      router.replace("/(tabs)")
    }
  }, [user, loading, segments, router])

  return null
}

export default function RootLayout() {
  return (
    <AuthProvider>
      <AuthGate />
      <StatusBar style="auto" />
      <Stack>
        <Stack.Screen name="(auth)" options={{ headerShown: false }} />
        <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
        <Stack.Screen name="onboarding" options={{ headerShown: false }} />
        <Stack.Screen name="rating" />
      </Stack>
    </AuthProvider>
  )
}
