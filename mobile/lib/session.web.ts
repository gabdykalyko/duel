import axios, { isAxiosError } from "axios"
import type { AxiosResponse, InternalAxiosRequestConfig } from "axios"

import { API_BASE } from "./config"

// How the web build is signed in: the Rails session cookie, httpOnly and
// SameSite=Lax, which no script on the page can read — so there is no token
// here at all, and nothing in localStorage. Changes carry the session's CSRF
// token (X-CSRF-Token). The phone app's Bearer token is in session.ts; these
// two files are the only place the clients differ.

let csrfToken: string | null = null
let csrfRequest: Promise<string> | null = null

const bare = axios.create({ baseURL: API_BASE, withCredentials: true })

async function currentCsrf(): Promise<string> {
  if (csrfToken) return csrfToken
  csrfRequest ??= bare.get("/auth/csrf").then((res) => {
    csrfToken = res.data.csrf_token as string
    return csrfToken
  }).finally(() => { csrfRequest = null })
  return csrfRequest
}

const SAFE_METHODS = ["get", "head", "options"]

/** The poll that hands out this client's kind of session. */
export const SIGN_IN_POLL_PATH = "/auth/telegram/session"

/** Sends the cookie, and the CSRF token with anything that changes state. */
export async function authorize(config: InternalAxiosRequestConfig): Promise<InternalAxiosRequestConfig> {
  config.withCredentials = true
  if (!SAFE_METHODS.includes((config.method ?? "get").toLowerCase())) {
    config.headers["X-CSRF-Token"] = await currentCsrf()
  }
  return config
}

/** The cookie cannot be read from here, so only the API can say: ask it. */
export async function mayBeSignedIn(): Promise<boolean> {
  return true
}

/** Signing in replaced the session, and with it the CSRF token. */
export async function keepSignIn(res: AxiosResponse): Promise<void> {
  csrfToken = (res.data?.csrf_token as string | undefined) ?? null
}

/** The API has ended the session (logout, account deleted, 401). */
export async function forgetSession(): Promise<void> {
  csrfToken = null
}

/** A change refused only because the CSRF token went stale (the session was
 *  replaced in another tab): drop it, so the retry fetches a fresh one. */
export function staleCsrf(error: unknown): boolean {
  if (!isAxiosError(error) || error.response?.status !== 422) return false
  if ((error.response.data as { code?: string } | undefined)?.code !== "invalid_csrf") return false
  csrfToken = null
  return true
}

/** The chat socket's address. The cookie comes with the handshake. */
export function cableUrl(apiBase: string): string | null {
  const absolute = new URL(apiBase, window.location.href)
  absolute.protocol = absolute.protocol === "https:" ? "wss:" : "ws:"
  return `${absolute.toString().replace(/\/$/, "")}/cable`
}

// --- The same for the generated client (lib/client.ts, openapi-fetch) ---

/** fetch's credentials: the session cookie goes with every call. */
export const FETCH_CREDENTIALS: RequestCredentials = "include"

/** Adds the CSRF token to a request of the generated client that changes state. */
export async function authorizeRequest(request: Request): Promise<Request> {
  if (!SAFE_METHODS.includes(request.method.toLowerCase())) {
    request.headers.set("X-CSRF-Token", await currentCsrf())
  }
  return request
}
