import { Linking } from "react-native"

// Opening the bot for "Sign in with Telegram": the link hands over to the
// Telegram app.
export function reserveTelegramWindow() {
  return {
    open: (url: string) => Linking.openURL(url),
    close: () => {},
  }
}
