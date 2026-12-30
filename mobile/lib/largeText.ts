import { useWindowDimensions } from "react-native"

// The system's text size is past what a layout of columns can take: from the
// first of iOS's accessibility sizes (and Android's largest). Screens stack
// and wrap there rather than capping the font.
export function useLargeText(): boolean {
  return useWindowDimensions().fontScale >= 1.35
}
