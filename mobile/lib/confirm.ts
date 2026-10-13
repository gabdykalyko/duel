import { Alert, Platform } from "react-native"

// Alert.alert with buttons is a no-op on react-native-web, so a destructive
// action behind it silently never happened on the web build. The browser's own
// confirm is the web equivalent; native keeps the system dialog.
export function confirmDestructive({
  title,
  message,
  confirmLabel,
  cancelLabel,
}: {
  title: string
  message: string
  confirmLabel: string
  cancelLabel: string
}): Promise<boolean> {
  if (Platform.OS === "web") {
    return Promise.resolve(window.confirm(title ? `${title}\n\n${message}` : message))
  }
  return new Promise((resolve) => {
    Alert.alert(title, message, [
      { text: cancelLabel, style: "cancel", onPress: () => resolve(false) },
      { text: confirmLabel, style: "destructive", onPress: () => resolve(true) },
    ], { cancelable: true, onDismiss: () => resolve(false) })
  })
}

/** A message with no choice in it — works on every platform. */
export function notify(message: string) {
  if (Platform.OS === "web") window.alert(message)
  else Alert.alert(message)
}
