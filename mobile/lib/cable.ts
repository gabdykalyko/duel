import { API_BASE, getTokenSync } from "./api"

// @rails/actioncable is written for a browser: it reaches for `document` to
// resolve the socket URL and to watch visibilitychange, and React Native has
// neither. The wire protocol is small enough to speak directly, so this file
// depends on nothing but the WebSocket RN already ships.
//
// The token rides in the query string — a WebSocket cannot carry an
// Authorization header — and `token` is filtered out of the API's logs.

/** What ConversationChannel broadcasts. `is_mine` is the reader's business. */
export interface IncomingMessage {
  id: number
  body: string
  sender_id: number
  read_at: string | null
  created_at: string
}

interface Handlers {
  onMessage: (message: IncomingMessage) => void
  /** Fires when the subscription is confirmed — the caller stops polling. */
  onConnected?: () => void
  /** Fires when it drops or is refused — the caller starts polling again. */
  onDisconnected?: () => void
}

// The chat screen polls while the socket is down, so a slow retry is plenty:
// this is a repair, not the path a message normally takes.
const RETRY_MS = 5000

function socketUrl(token: string): string {
  return `${API_BASE.replace(/^http/, "ws")}/cable?token=${encodeURIComponent(token)}`
}

/**
 * Listen to one conversation. Returns the unsubscribe.
 *
 * Returns a no-op and never reports a connection when there is no token, so a
 * caller that polls as a fallback simply keeps polling.
 */
export function subscribeToConversation(conversationId: number, handlers: Handlers): () => void {
  const token = getTokenSync()
  if (!token) return () => {}

  const identifier = JSON.stringify({ channel: "ConversationChannel", id: conversationId })
  let socket: WebSocket | null = null
  let retry: ReturnType<typeof setTimeout> | null = null
  let stopped = false

  const open = () => {
    if (stopped) return
    socket = new WebSocket(socketUrl(token))

    socket.onmessage = (event) => {
      let data: {
        type?: string
        reconnect?: boolean
        message?: { message?: IncomingMessage }
      }
      try {
        data = JSON.parse(String(event.data))
      } catch {
        return
      }

      if (data.type === "welcome") {
        socket?.send(JSON.stringify({ command: "subscribe", identifier }))
      } else if (data.type === "confirm_subscription") {
        handlers.onConnected?.()
      } else if (data.type === "reject_subscription") {
        handlers.onDisconnected?.()
      } else if (data.type === "disconnect") {
        // The server says why. `unauthorized` comes with reconnect: false —
        // retrying with the same rejected token would only spin.
        if (data.reconnect === false) stopped = true
        handlers.onDisconnected?.()
      } else if (data.type === undefined && data.message?.message) {
        handlers.onMessage(data.message.message)
      }
    }

    socket.onclose = () => {
      handlers.onDisconnected?.()
      if (!stopped) retry = setTimeout(open, RETRY_MS)
    }
    socket.onerror = () => {
      // onclose follows and handles the retry.
    }
  }

  open()

  return () => {
    stopped = true
    if (retry) clearTimeout(retry)
    socket?.close()
  }
}
