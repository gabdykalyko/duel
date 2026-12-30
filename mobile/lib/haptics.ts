// A short confirmation in the hand for what was sent: a challenge, a result,
// an acceptance. Never the only sign — the screen says it too.
import * as Haptics from "expo-haptics"

export function successHaptic(): void {
  Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {})
}
