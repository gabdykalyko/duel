import { createConsumer } from "@rails/actioncable"
import type { Consumer, Subscription } from "@rails/actioncable"
import { getToken } from "./api"

// A browser cannot set an Authorization header on a WebSocket, so the JWT
// rides in the query string. It is the same token the REST calls carry, and
// the API keeps `token` out of its logs.
//
// In development the socket goes to /cable on this origin and Vite proxies it
// to Rails, which keeps it same-origin and out of CORS entirely. A deployed
// client points VITE_CABLE_URL at the API.
const CABLE_PATH = import.meta.env.VITE_CABLE_URL || "/cable"

// One socket per tab. Action Cable multiplexes every channel over it, so
// opening a second one would only cost a connection.
let consumer: Consumer | null = null

function getConsumer(): Consumer | null {
  const token = getToken()
  if (!token) return null
  if (!consumer) consumer = createConsumer(`${CABLE_PATH}?token=${encodeURIComponent(token)}`)
  return consumer
}

/** The token is baked into the socket URL, so a new session needs a new one. */
export function resetCable() {
  consumer?.disconnect()
  consumer = null
}

/** What ConversationChannel broadcasts. `is_mine` is the reader's business. */
export interface IncomingMessage {
  id: number
  body: string
  sender_id: number
  read_at: string | null
  created_at: string
}

interface ConversationHandlers {
  onMessage: (message: IncomingMessage) => void
  /** Fires when the socket is live — the caller stops polling. */
  onConnected?: () => void
  /** Fires when it drops or is rejected — the caller starts polling again. */
  onDisconnected?: () => void
}

/**
 * Listen to one conversation. Returns the unsubscribe.
 *
 * Returns a no-op and never reports a connection when there is no token or the
 * socket cannot be built, so a caller that polls as a fallback keeps polling.
 */
export function subscribeToConversation(
  conversationId: number,
  handlers: ConversationHandlers,
): () => void {
  const cable = getConsumer()
  if (!cable) return () => {}

  let subscription: Subscription | null = null
  try {
    subscription = cable.subscriptions.create(
      { channel: "ConversationChannel", id: conversationId },
      {
        connected: () => handlers.onConnected?.(),
        disconnected: () => handlers.onDisconnected?.(),
        rejected: () => handlers.onDisconnected?.(),
        received: (data: { message?: IncomingMessage }) => {
          if (data?.message) handlers.onMessage(data.message)
        },
      },
    )
  } catch {
    handlers.onDisconnected?.()
    return () => {}
  }

  return () => subscription?.unsubscribe()
}
