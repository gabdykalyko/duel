import type { AxiosResponse, InternalAxiosRequestConfig } from "axios"
import * as SecureStore from "expo-secure-store"

// How the phone app is signed in: a JWT in expo-secure-store, sent as Bearer.
// The web build is signed in by the Rails session cookie instead and never
// sees a token (session.web.ts). This file and that one are the only place
// the two differ (docs/decisions.md, "The web build signs in with a cookie,
// the phone with a token").

const TOKEN_KEY = "duel.token"

let memoToken: string | null = null

// Read once, as soon as this module loads, and every request waits for it.
// Screens mount and fetch before AuthProvider's effect runs (children's
// effects run first), so a token read from there arrived after the first
// requests and they went out anonymous: 401, and an empty inbox on launch.
const storedTokenRead: Promise<void> = SecureStore.getItemAsync(TOKEN_KEY)
  .then((token) => { memoToken = memoToken ?? token })
  .catch(() => {})

async function setToken(token: string | null) {
  memoToken = token
  if (token) await SecureStore.setItemAsync(TOKEN_KEY, token)
  else await SecureStore.deleteItemAsync(TOKEN_KEY)
}

/** The poll that hands out this client's kind of session. */
export const SIGN_IN_POLL_PATH = "/auth/telegram/poll"

/** Adds the credential to a request. */
export async function authorize(config: InternalAxiosRequestConfig): Promise<InternalAxiosRequestConfig> {
  await storedTokenRead
  if (memoToken) config.headers.Authorization = `Bearer ${memoToken}`
  return config
}

/** Whether asking the API who we are can succeed: only with a stored token. */
export async function mayBeSignedIn(): Promise<boolean> {
  await storedTokenRead
  return memoToken !== null
}

/** Keeps what a confirmed sign-in handed over: the JWT in Authorization. */
export async function keepSignIn(res: AxiosResponse): Promise<void> {
  const header = res.headers?.authorization || res.headers?.Authorization
  const jwt = header ? String(header).replace(/^Bearer\s+/i, "") : null
  if (!jwt) throw new Error("No token in the sign-in response")
  await setToken(jwt)
}

/** Forgets the session on this device. */
export async function forgetSession(): Promise<void> {
  await setToken(null)
}

/** A request that failed only because of a stale CSRF token, worth one retry.
 *  Bearer requests carry none, so never. */
export function staleCsrf(_error: unknown): boolean {
  return false
}

/** The chat socket's address, or null when there is nothing to sign it in
 *  with. A WebSocket cannot carry a header, so the token rides in the query
 *  (filtered out of the API's logs). */
export function cableUrl(apiBase: string): string | null {
  if (!memoToken) return null
  return `${apiBase.replace(/^http/, "ws")}/cable?token=${encodeURIComponent(memoToken)}`
}

// --- The same for the generated client (lib/client.ts, openapi-fetch) ---

/** fetch's credentials: the phone sends its token, never a cookie. */
export const FETCH_CREDENTIALS: RequestCredentials = "omit"

/** Adds the Bearer token to a request of the generated client. */
export async function authorizeRequest(request: Request): Promise<Request> {
  await storedTokenRead
  if (memoToken) request.headers.set("Authorization", `Bearer ${memoToken}`)
  return request
}
