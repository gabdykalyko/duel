import type { ReactNode } from "react"

// The app at full width. On a phone there is nothing to frame; the web build
// keeps a phone-like column on a wide screen (WebFrame.web.tsx).
export default function WebFrame({ children }: { children: ReactNode }) {
  return <>{children}</>
}
