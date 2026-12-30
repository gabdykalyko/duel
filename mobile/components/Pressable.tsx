import { Pressable as RNPressable, type PressableProps } from "react-native"

// Every Pressable in the app comes from here: VoiceOver and TalkBack are told
// it is a button unless the screen says it is something else (a radio, a
// checkbox, a link). React Native gives it no role at all by itself.
export function Pressable({ accessibilityRole, ...props }: PressableProps) {
  const pressable = !!(props.onPress || props.onLongPress)
  return <RNPressable accessibilityRole={accessibilityRole ?? (pressable ? "button" : undefined)} {...props} />
}
