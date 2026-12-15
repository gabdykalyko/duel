import { Alert } from "react-native"

// The system dialog for a destructive action: resolves true only on confirm.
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
  return new Promise((resolve) => {
    Alert.alert(title, message, [
      { text: cancelLabel, style: "cancel", onPress: () => resolve(false) },
      { text: confirmLabel, style: "destructive", onPress: () => resolve(true) },
    ], { cancelable: true, onDismiss: () => resolve(false) })
  })
}

/** A message with no choice in it. */
export function notify(message: string) {
  Alert.alert(message)
}
