import Constants from "expo-constants"
import * as Device from "expo-device"
import * as Notifications from "expo-notifications"
import * as SecureStore from "expo-secure-store"
import { Platform } from "react-native"

import { fetchClient } from "./client"

// Push on the phone (STANDARDS §8): the same events as the bell, through Expo's
// Push Service. A push carries the kind and where the tap leads, never a name
// or a message (PushNotificationJob).

// Shown while the app is open too: a challenge is worth interrupting for.
Notifications.setNotificationHandler({
  handleNotification: async () => ({
    shouldShowBanner: true,
    shouldShowList: true,
    shouldPlaySound: true,
    shouldSetBadge: false,
  }),
})

const CHANNEL = "events"
const PUSH_TOKEN_KEY = "duel.pushToken"
// The secret the API handed this phone with its first registration. It stays
// through sign-outs: whoever signs in next on this phone shows it to take the
// push token over, which somebody who only knows the token cannot.
const PUSH_SECRET_KEY = "duel.pushSecret"

// This phone's Expo push token, or null when there is none to be had: a
// simulator, a refusal, no network, no EAS project id yet, or Expo Go on
// Android (no push since SDK 53). None of those may stop the app; they only
// mean no push.
async function obtainPushToken(channelName: string): Promise<string | null> {
  if (!Device.isDevice) return null
  try {
    if (Platform.OS === "android") {
      await Notifications.setNotificationChannelAsync(CHANNEL, { name: channelName, importance: Notifications.AndroidImportance.HIGH })
    }
    const existing = await Notifications.getPermissionsAsync()
    const status = existing.granted ? "granted" : (await Notifications.requestPermissionsAsync()).status
    if (status !== "granted") return null

    const projectId = Constants.expoConfig?.extra?.eas?.projectId ?? Constants.easConfig?.projectId
    if (!projectId) return null
    return (await Notifications.getExpoPushTokenAsync({ projectId })).data
  } catch {
    return null
  }
}

/** Whenever someone is signed in: make sure this phone gets their push.
 *  Repeated on every launch, which also picks up a permission granted later. */
export async function registerThisDevice(channelName: string, locale: string) {
  const token = await obtainPushToken(channelName)
  if (!token) return
  try {
    const secret = await SecureStore.getItemAsync(PUSH_SECRET_KEY).catch(() => null)
    const { data } = await fetchClient.POST("/push_devices", {
      body: {
        token,
        platform: Platform.OS === "ios" ? "ios" : "android",
        locale: locale as "ru" | "kk" | "en",
        ...(secret ? { device_secret: secret } : {}),
      },
    })
    if (data?.device_secret) await SecureStore.setItemAsync(PUSH_SECRET_KEY, data.device_secret)
    await SecureStore.setItemAsync(PUSH_TOKEN_KEY, token)
  } catch {
    // The bell works without push.
  }
}

/** Before signing out: this phone stops hearing about the account. */
export async function unregisterThisDevice() {
  const token = await SecureStore.getItemAsync(PUSH_TOKEN_KEY).catch(() => null)
  if (!token) return
  try {
    await fetchClient.DELETE("/push_devices", { body: { token } })
  } catch {
    // Signing out goes on regardless.
  }
  await SecureStore.deleteItemAsync(PUSH_TOKEN_KEY).catch(() => {})
}

/** A tap on a push opens where it points (data.url, an app path). */
export function onPushTapped(open: (url: string) => void): () => void {
  const sub = Notifications.addNotificationResponseReceivedListener((response) => {
    const url = response.notification.request.content.data?.url
    if (typeof url === "string" && url.startsWith("/")) open(url)
  })
  return () => sub.remove()
}
