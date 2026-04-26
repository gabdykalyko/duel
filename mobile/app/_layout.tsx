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
    if (!user && !inAuthGroup) {
      router.replace("/(auth)/login")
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
      <Stack screenOptions={{ headerShown: false }}>
        <Stack.Screen name="(auth)" />
        <Stack.Screen name="(tabs)" />
      </Stack>
    </AuthProvider>
  )
}
