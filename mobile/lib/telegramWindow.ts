import { Linking } from "react-native"

// Opening the bot for "Sign in with Telegram". On a phone the link simply
// hands over to Telegram; the web build has to claim its tab inside the click
// (telegramWindow.web.ts).
export function reserveTelegramWindow() {
  return {
    open: (url: string) => Linking.openURL(url),
    close: () => {},
  }
}
