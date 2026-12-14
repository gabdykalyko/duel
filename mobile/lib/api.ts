import axios, { AxiosError } from "axios"
import * as SecureStore from "expo-secure-store"
import { Platform } from "react-native"

// Where the Rails API lives. EXPO_PUBLIC_API_BASE wins (for prod builds).
// Default to localhost:3030 (works for web target + same-machine simulator).
export const API_BASE = process.env.EXPO_PUBLIC_API_BASE || "http://localhost:3030"

export type Locale = "ru" | "kk" | "en"
export type Gender = "male" | "female" | "other" | "prefer_not_to_say"
/** An NTRP level, the scale Almaty's amateur tournaments use ("up to 3.5"). */
export type Level = "2.0" | "2.5" | "3.0" | "3.5" | "4.0" | "4.5" | "5.0" | "5.5"
export const NTRP_LEVELS: Level[] = ["2.0", "2.5", "3.0", "3.5", "4.0", "4.5", "5.0", "5.5"]

export interface User {
  id: number
  /** Optional; shared with opponents only behind show_phone_to_opponents. */
  phone: string | null
  /** The Telegram the account signs in with, when it has a @username. */
  telegram_username: string | null
  phone_verified_at: string | null
  email: string | null
  first_name: string | null
  last_name: string | null
  full_name: string | null
  locale: Locale
  city: string | null
  district: string | null
  gender: Gender | null
  dob: string | null
  bio: string | null
  admin: boolean
  created_at: string
  /** Null until the player has answered or skipped the onboarding questions. */
  onboarded_at: string | null
  /** Unguessable; the link a player may hand out to their own card. */
  invite_token: string
  photo_url: string | null
  ratings: Rating[]
  turnout: Turnout
  regular_at: CourtRegular[]
  /** False when the terms changed since this player accepted them: ask again. */
  terms_current: boolean
  show_in_leaderboard: boolean
  show_full_name: boolean
  show_phone_to_opponents: boolean
  show_city: boolean
  show_district: boolean
}

/** «Завсегдатай корта»: the most confirmed matches on a listed court in 90 days. */
export interface CourtRegular {
  court_id: number
  label: string
  matches: number
}

export interface PublicUser {
  id: number
  first_name: string | null
  bio: string | null
  last_name: string | null
  full_name: string | null
  city: string | null
  district: string | null
  photo_url: string | null
  /**
   * Only ever present on GET /players/:id, and only for someone this player
   * agreed to play who left `show_phone_to_opponents` on. Absent otherwise —
   * the key itself does not appear.
   */
  phone?: string
  /** The player deleted their account; `full_name` already says so. */
  deleted: boolean
}

export interface Sport {
  id: number
  slug: string
  active: boolean
  name: string
  name_translations: Record<Locale, string>
}

export interface Rating {
  id: number
  matches_played: number
  sport_slug: string
  sport_name: string
  /** The NTRP the player named (onboarding). */
  level: Level | null
  /** The NTRP to show: named while provisional, from the rating after. */
  ntrp: Level | null
  /** Null until the rating is calibrated — see `provisional`. */
  score: number | null
  provisional: boolean
  matches_to_calibrate: number
  confidence: "low" | "medium" | "high"
  /** The rating deviation as a percentage: 0 for a stranger, 100 for a regular. */
  reliability: number
}

/** Agreed games turned up for, and missed (a recorded no-show or a cancellation inside the last day). */
export interface Turnout {
  attended: number
  missed: number
}

export interface Challenge {
  id: number
  status: "pending" | "accepted" | "declined" | "cancelled" | "played" | "expired" | "no_show"
  proposed_at: string
  accepted_at: string | null
  /** Who said "I'll be there", by role. */
  confirmed: { challenger: boolean; opponent: boolean }
  cancelled_by_id: number | null
  /** Called off inside the last day before the game. */
  cancelled_late: boolean
  /** The player recorded as not having come. */
  no_show_user_id: number | null
  /** Until when the player who came can record that the other did not. */
  no_show_until: string | null
  /** Set on a league pairing. */
  league: { season_id: number; season_name: string; division_name: string } | null
  /** False for a friendly: recorded and confirmed, but moves no rating. Fixed once sent. */
  rated: boolean
  /** Set on a ladder challenge: declining it or letting it lapse gives the place up. */
  ladder: { id: number; name: string } | null
  scheduled_for: string | null
  location: string | null
  /** When an unanswered challenge lapses. Null once it has been answered. */
  expires_at: string | null
  message: string | null
  /** Set when this challenge answers an open posting (see `OpenGame`). */
  open_game_id: number | null
  created_at: string
  sport: Sport
  challenger: PublicUser
  opponent: PublicUser
}

export interface Conversation {
  id: number
  status: "requested" | "accepted" | "declined"
  requester_id: number
  last_message_at: string | null
  unread_count: number
  other_user: PublicUser
  can_send: boolean
  last_message: { id: number; body: string; sender_id: number; created_at: string } | null
  /** The other end is the developer ("Write to the developer"). */
  support: boolean
}

export interface ChatMessage {
  id: number
  body: string
  sender_id: number
  read_at: string | null
  created_at: string
  is_mine: boolean
}

export interface PlayerListItem {
  /** Null for a player who opted out of the leaderboard: no listing, no standing. */
  rank: number | null
  /** Null until the rating is calibrated — see `provisional`. */
  score: number | null
  provisional: boolean
  matches_to_calibrate: number
  confidence: "low" | "medium" | "high"
  reliability: number
  /** A game either of you could win: the viewer's chance is between 35% and 65%. */
  even_match: boolean
  /** The viewer's chance, in percent. Only on a profile, and only when both scores are public. */
  win_chance?: number | null
  /** Only on a profile. */
  turnout?: Turnout
  /** Only on a profile. */
  regular_at?: CourtRegular[]
  matches_played: number
  level: Level | null
  user: PublicUser
}

const TOKEN_KEY = "duel.token"

// Cross-platform token storage: SecureStore on native, localStorage on web.
async function getStoredToken(): Promise<string | null> {
  if (Platform.OS === "web") return localStorage.getItem(TOKEN_KEY)
  return SecureStore.getItemAsync(TOKEN_KEY)
}
async function setStoredToken(token: string | null) {
  if (Platform.OS === "web") {
    if (token) localStorage.setItem(TOKEN_KEY, token)
    else localStorage.removeItem(TOKEN_KEY)
    return
  }
  if (token) await SecureStore.setItemAsync(TOKEN_KEY, token)
  else await SecureStore.deleteItemAsync(TOKEN_KEY)
}

let memoToken: string | null = null

// Read once, as soon as this module loads, and every request waits for it.
// Screens mount and fetch before AuthProvider's effect runs (children's
// effects run first), so a token read from there arrived after the first
// requests and they went out anonymous: 401, and an empty inbox on launch.
const storedTokenRead: Promise<void> = getStoredToken()
  .then((token) => { memoToken = memoToken ?? token })
  .catch(() => {})

export async function loadToken(): Promise<string | null> {
  await storedTokenRead
  return memoToken
}
export function getTokenSync(): string | null {
  return memoToken
}
export async function setToken(token: string | null) {
  memoToken = token
  await setStoredToken(token)
}

export const api = axios.create({ baseURL: API_BASE })

api.interceptors.request.use(async (config) => {
  await storedTokenRead
  if (memoToken) config.headers.Authorization = `Bearer ${memoToken}`
  return config
})

function tokenFromHeaders(headers: any): string | null {
  const auth = headers?.authorization || headers?.Authorization
  if (!auth) return null
  return auth.toString().replace(/^Bearer\s+/i, "")
}

export interface ApiError {
  message: string
  status?: number
  errors?: string[]
}

export function unwrapError(err: unknown): ApiError {
  const e = err as AxiosError<{ error?: string; errors?: string[] }>
  if (e.response) {
    return {
      status: e.response.status,
      errors: e.response.data?.errors,
      message: e.response.data?.error || e.response.data?.errors?.join(", ") || `HTTP ${e.response.status}`,
    }
  }
  return { message: e.message || "Network error" }
}

// --- Auth ---

export type TelegramLoginStatus = "pending" | "confirmed" | "rejected" | "expired" | "suspended"

/** Step one of "Sign in with Telegram": the server makes the token and the
 *  secret (the app has no secure random source to hand) and answers with the
 *  t.me link to open. The screen does not let anyone this far without ticking
 *  the terms box; the API refuses a start without it. */
export async function startTelegramLogin(device: string): Promise<{ url: string; token: string; secret: string }> {
  return (await api.post("/auth/telegram", { accept_terms: true, device })).data
}

/** Step two, every couple of seconds until the bot has an answer. A 410 or a
 *  403 carries the final status; a 429 means "keep waiting". On "confirmed"
 *  the token is stored before this returns. */
export async function pollTelegramLogin(
  token: string,
  secret: string,
): Promise<{ status: TelegramLoginStatus; user?: User; new_user?: boolean; error?: string }> {
  const res = await api.post(
    "/auth/telegram/poll",
    { token, secret },
    { validateStatus: (s) => s === 200 || s === 403 || s === 410 || s === 429 },
  )
  if (res.status === 429) return { status: "pending" }
  if (res.data.status === "confirmed") {
    const jwt = tokenFromHeaders(res.headers)
    if (!jwt) throw new Error("No token in the sign-in response")
    await setToken(jwt)
  }
  return res.data
}

export async function logout(): Promise<void> {
  try {
    await api.delete("/logout")
  } finally {
    await setToken(null)
  }
}

/** Closes the account for good. Every token it held stops working. */
export async function deleteAccount(): Promise<void> {
  await api.delete("/me")
  await setToken(null)
}

// --- Profile ---
export async function getMe(): Promise<User> {
  const res = await api.get("/me")
  return res.data.user
}
export async function updateMe(patch: Partial<User>): Promise<User> {
  const res = await api.patch("/me", { user: patch })
  return res.data.user
}

export async function uploadPhotoFromAsset(asset: { uri: string; file?: Blob | File; fileName?: string | null; mimeType?: string | null }): Promise<User> {
  const fd = new FormData()
  if (asset.file) {
    fd.append("photo", asset.file as any, asset.fileName || "photo.jpg")
  } else {
    fd.append("photo", { uri: asset.uri, name: asset.fileName || "photo.jpg", type: asset.mimeType || "image/jpeg" } as any)
  }
  const res = await api.post("/me/photo", fd, { headers: { "Content-Type": "multipart/form-data" } })
  return res.data.user
}

export async function deletePhoto(): Promise<User> {
  const res = await api.delete("/me/photo")
  return res.data.user
}

// --- Sports ---
export async function listSports(): Promise<Sport[]> {
  const res = await api.get("/sports")
  return res.data.sports
}

// --- Players ---
export interface PlayerListResponse {
  players: PlayerListItem[]
  meta: {
    page: number; per_page: number; total: number; total_pages: number; sport: Sport
    /** Players still calibrating under the same filters: the «Новички» tab. */
    calibrating?: number
    /** The viewer's place in the ranked table under the same filters; null when not in it. */
    you?: Standing | null
  }
}

/** A player one place from the viewer: the gap is on the NTRP scale, never 0.00. */
export interface Neighbour { rank: number; score: number | null; gap: number; user: PublicUser }
export interface Standing { rank: number; score: number | null; ahead: Neighbour | null; behind: Neighbour | null }

export async function listPlayers(params: {
  sport?: string; city?: string; district?: string; level?: Level
  /** The ranked table, or the players still calibrating; absent means both. */
  standing?: "ranked" | "calibrating"
  page?: number; per_page?: number
} = {}): Promise<PlayerListResponse> {
  const res = await api.get("/players", { params })
  return res.data
}

// --- Challenges ---
export async function listChallenges(params: { status?: Challenge["status"] } = {}): Promise<Challenge[]> {
  const res = await api.get("/challenges", { params })
  return res.data.challenges
}

export type VersusClubPlayer = "usually_win" | "even" | "usually_lose"
export type Tournaments = "regularly" | "tried" | "never"
export type Serve = "reliable" | "half" | "not_yet"

export interface SelfAssessment {
  versus_club_player: VersusClubPlayer
  tournaments: Tournaments
  serve: Serve
}

/** The onboarding self-assessment: a starting point, refused once you have played. */
export async function setLevel(level: Level, sport = "tennis"): Promise<Rating> {
  const res = await api.patch("/me/level", { level, sport })
  return res.data.rating
}
export async function submitSelfAssessment(answers: SelfAssessment): Promise<{ rating: Rating; user: User }> {
  const res = await api.patch("/me/level", { answers })
  return res.data
}
export async function skipOnboarding(): Promise<User> {
  const res = await api.post("/me/onboarding/skip")
  return res.data.user
}
export interface Court {
  id: number
  name: string
  city: string
  district: string | null
  address: string | null
  phone: string | null
  url: string | null
  label: string
  /** Null until the operator puts the court on the map. */
  latitude: number | null
  longitude: number | null
  /** Signed in only: whether I follow it ("My courts"). */
  followed?: boolean
}
export interface CityOption {
  /** Stored on the profile and compared by the leaderboard filter. */
  value: string
  /** What the person reads, in the current language. */
  label: string
}

export async function listCities(): Promise<{ cities: CityOption[]; default: string }> {
  return (await api.get("/cities")).data
}
export async function listCourts(city?: string): Promise<Court[]> {
  return (await api.get("/courts", { params: city ? { city } : {} })).data.courts
}

/** "My courts": hear about new postings there. */
export async function followCourt(id: number): Promise<void> {
  await api.post(`/courts/${id}/follow`)
}

export async function unfollowCourt(id: number): Promise<void> {
  await api.delete(`/courts/${id}/follow`)
}
export async function getInvite(token: string): Promise<PlayerListItem> {
  return (await api.get(`/i/${token}`)).data.player
}
export async function getPlayer(id: number, sport = "tennis"): Promise<PlayerListItem> {
  const res = await api.get(`/players/${id}`, { params: { sport } })
  return res.data.player
}
export async function createChallenge(input: { opponent_id: number; sport_id: number; scheduled_for?: string | null; location?: string | null; message?: string | null; rated?: boolean }): Promise<Challenge> {
  const res = await api.post("/challenges", { challenge: input })
  return res.data.challenge
}
export async function acceptChallenge(id: number) { return (await api.patch(`/challenges/${id}/accept`)).data.challenge as Challenge }
export async function declineChallenge(id: number) { return (await api.patch(`/challenges/${id}/decline`)).data.challenge as Challenge }
export async function cancelChallenge(id: number)  { return (await api.patch(`/challenges/${id}/cancel`)).data.challenge as Challenge }
/** "I'll be there" — the other player is told. */
export async function attendChallenge(id: number)  { return (await api.patch(`/challenges/${id}/attend`)).data.challenge as Challenge }
/** The game's time has passed and the other player did not come. */
export async function reportNoShow(id: number)     { return (await api.patch(`/challenges/${id}/no_show`)).data.challenge as Challenge }

// --- Chat ---
export async function listConversations(status?: Conversation["status"]): Promise<Conversation[]> {
  const res = await api.get("/conversations", { params: status ? { status } : {} })
  return res.data.conversations
}
export async function openConversation(userId: number): Promise<Conversation> {
  const res = await api.post(`/conversations/with/${userId}`)
  return res.data.conversation
}
export async function listMessages(id: number, afterId?: number): Promise<ChatMessage[]> {
  const res = await api.get(`/conversations/${id}/messages`, { params: afterId ? { after_id: afterId } : {} })
  return res.data.messages
}
export async function sendMessage(id: number, body: string): Promise<ChatMessage> {
  const res = await api.post(`/conversations/${id}/messages`, { message: { body } })
  return res.data.message
}
export async function getConversation(id: number): Promise<Conversation> {
  const res = await api.get(`/conversations/${id}`)
  return res.data.conversation
}
export async function markRead(id: number) { await api.post(`/conversations/${id}/read`) }

// --- Matches ---
// --- Open games ---

/**
 * "Free then, there — who's in?" Answering one sends its author an ordinary
 * challenge for that time and place; the author accepts one from the
 * challenges tab, which fills the posting and declines the rest.
 */
export interface OpenGame {
  id: number
  /** False for a friendly posting; the challenge that answers it inherits it. */
  rated: boolean
  starts_at: string
  city: string
  location: string
  court_id: number | null
  /** Free text from the author: what the court costs, who pays, the surface. */
  note: string | null
  /** "past" is derived: a posting simply stops being listed once its time comes. */
  state: "open" | "filled" | "withdrawn" | "past"
  sport: Sport
  author: PublicUser
  author_rating: { score: number | null; provisional: boolean; matches_to_calibrate: number; level: Level | null; reliability: number }
  /** Who the author wants to play; null at either end is open. */
  min_level: Level | null
  max_level: Level | null
  /** Whether the viewer's rating is inside that range. Null without a rating. */
  fits_my_level: boolean | null
  /** Kilometres to the posting's court, when the feed was asked "near me" and the court is on the map. */
  distance_km: number | null
  /** Whether the author is a game the viewer could win or lose. */
  even_match: boolean | null
  is_mine: boolean
  pending_responses: number
  /** The viewer's own live response, if any. */
  my_response: { challenge_id: number; status: "pending" | "accepted" } | null
  created_at: string
}

export type FeedWhen = "" | "soon" | "today" | "tomorrow" | "week"

/** The "I want to play tonight" filters of the feed; any together. */
export interface FeedFilters {
  when: FeedWhen
  courtIds: number[]
  /** Only postings whose level range takes me. */
  levelMine: boolean
  /** Where I am now, rounded to about a kilometre: sorts nearest court first. Never stored. */
  near: { lat: number; lng: number } | null
}

export async function listOpenGames(params: { sport?: string; city?: string; mine?: boolean; filters?: FeedFilters } = {}): Promise<OpenGame[]> {
  const f = params.filters
  const res = await api.get("/open_games", {
    params: {
      sport: params.sport ?? "tennis",
      city: params.city || undefined,
      mine: params.mine ? 1 : undefined,
      when: f?.when || undefined,
      court_ids: f?.courtIds.length ? f.courtIds.join(",") : undefined,
      level: f?.levelMine ? "mine" : undefined,
      near: f?.near ? `${f.near.lat.toFixed(2)},${f.near.lng.toFixed(2)}` : undefined,
    },
  })
  return res.data.open_games
}

export async function createOpenGame(input: { sport_id: number; starts_at: string; city: string; location: string; court_id?: number | null; note?: string | null; min_level?: Level | null; max_level?: Level | null; rated?: boolean }): Promise<OpenGame> {
  return (await api.post("/open_games", { open_game: input })).data.open_game
}

export async function respondToOpenGame(id: number, message?: string | null): Promise<Challenge> {
  return (await api.post(`/open_games/${id}/respond`, { open_game: { message: message || null } })).data.challenge
}

export async function withdrawOpenGame(id: number): Promise<OpenGame> {
  return (await api.patch(`/open_games/${id}/withdraw`)).data.open_game
}

export interface Match {
  id: number
  status: "reported" | "confirmed" | "disputed" | "voided"
  played_at: string
  reported_at: string
  confirmed_at: string | null
  score_data: { sets?: [number, number][] }
  winner_id: number
  sport: Sport
  player1: PublicUser
  player2: PublicUser
  auto_confirm_at: string | null
  /** When an unresolved dispute writes the match off. Null unless disputed. */
  void_at: string | null
  /** Whether the reporter still has their one correction left. */
  correctable: boolean
  challenge_id: number | null
  reporter_id: number
  /** "skipped_gap" means the +400 mu cap left both ratings where they were. */
  /** "friendly": agreed as a game that moves no rating. */
  rating_outcome: "pending" | "applied" | "skipped_gap" | "friendly"
  rating_gap_cap: number
  /** Points each player gained or lost; null while that player was calibrating. */
  rating_deltas: { player1: number | null; player2: number | null }
  /** The viewer's own answer to "would you play them again?"; null before answering. Nobody else sees it. */
  my_feedback?: boolean | null
}
export async function reportMatch(challengeId: number, input: { winner_id: number; played_at?: string; score_data: Match["score_data"] }): Promise<Match> {
  const res = await api.post(`/challenges/${challengeId}/matches`, { match: input })
  return res.data.match
}
export async function listMatches(): Promise<Match[]> {
  const res = await api.get("/matches")
  return res.data.matches
}
export async function confirmMatch(id: number) { return (await api.patch(`/matches/${id}/confirm`)).data.match as Match }
export async function correctMatch(id: number, input: { winner_id: number; score_data: Match["score_data"] }) {
  return (await api.patch(`/matches/${id}/correct`, { match: input })).data.match as Match
}
export async function disputeMatch(id: number) { return (await api.patch(`/matches/${id}/dispute`)).data.match as Match }

// --- Blocks ---
export async function listBlocks(): Promise<PublicUser[]> {
  const res = await api.get("/blocks")
  return res.data.blocked
}
export async function blockUser(userId: number): Promise<PublicUser> {
  const res = await api.post("/blocks", { user_id: userId })
  return res.data.blocked
}
export async function unblockUser(userId: number): Promise<void> {
  await api.delete(`/blocks/${userId}`)
}

// --- Reports ---
// Blocking protects you and tells nobody. A report is the other half: it
// changes nothing between the two players and reaches whoever runs the
// community.

/** Mirrors the server enum, in the order the form offers them. */
export const REPORT_REASONS = ["no_show", "wrong_score", "harassment", "fake_profile", "spam", "other"] as const
export type ReportReason = (typeof REPORT_REASONS)[number]

export interface Report {
  id: number
  reason: ReportReason
  status: "open" | "reviewed" | "dismissed"
  details: string | null
  created_at: string
  reported: PublicUser
}

/** Only your own — nobody can count the reports filed about them. */
export async function listReports(): Promise<Report[]> {
  const res = await api.get("/reports")
  return res.data.reports
}

export async function reportUser(input: {
  user_id: number
  reason: ReportReason
  details?: string | null
  /** Most people who report also want it to stop; one request does both. */
  block?: boolean
}): Promise<{ report: Report; blocked: boolean }> {
  const res = await api.post("/reports", input)
  return res.data
}

// --- Notifications ---
export type NotificationKind =
  | "challenge_received"
  | "challenge_accepted"
  | "challenge_declined"
  | "challenge_cancelled"
  | "match_reported"
  | "match_confirmed"
  | "match_disputed"
  | "conversation_requested"
  | "conversation_accepted"
  | "match_corrected"
  | "match_voided"
  /** Operators only. */
  | "report_filed"
  | "open_game_responded"
  | "open_game_closed"
  /** `data.reminder` is "day" or "soon". */
  | "game_reminder"
  | "game_attending"
  | "no_show_reported"
  | "game_scheduled"
  | "league_started"
  | "league_finished"
  /** `data.milestone`: first_match, calibrated, tenth_match, upset, welcome_back, court_regular. */
  | "milestone"
  /** News from the operator: `data.text` is already in the reader's language. */
  | "announcement"
  /** A posting you answered and lost is free again. */
  | "open_game_reopened"
  /** `data.result`: won, walkover (up), lost, walkover_lost (down); `data.position` is the new place. */
  | "ladder_moved"
  /** `data.court`, `data.actor_full_name` (the opponent), `data.arena_name`. */
  | "arena_paired"
  /** `data.place` of `data.players`, `data.points`, `data.arena_name`. */
  | "arena_finished"
  /** A new posting at a court I follow: `data.court_label`, `data.scheduled_for`, `data.actor_full_name`. */
  | "open_game_nearby"

export interface Notification {
  id: number
  kind: NotificationKind
  data: {
    actor_full_name?: string
    sport_name?: string
    challenge_id?: number
    match_id?: number
    conversation_id?: number
    message?: string | null
    you_won?: boolean
    report_id?: number
    reported_id?: number
    reported_name?: string
    reason?: ReportReason
    open_game_id?: number
    starts_at?: string
    /** On game reminders, attendance and no-shows. */
    scheduled_for?: string
    location?: string | null
    reminder?: "day" | "soon"
    /** On league notifications. */
    season_id?: number
    season_name?: string
    division_name?: string
    opponents?: number
    place?: number
    players?: number
    /** On milestones. */
    milestone?: "first_match" | "calibrated" | "tenth_match" | "upset" | "welcome_back" | "court_regular"
    /** On arena notifications. */
    arena_id?: number
    arena_name?: string
    court?: number
    points?: number
    /** On ladder_moved. */
    ladder_name?: string
    result?: "won" | "walkover" | "lost" | "walkover_lost"
    position?: number
    /** On court_regular. */
    court_label?: string
    matches?: number
    score?: number
    gap?: number
    days?: number
    /** On announcements. */
    text?: string
    link?: string | null
  }
  read_at: string | null
  created_at: string
  href: string | null
}

export async function listNotifications(unread = false): Promise<{ notifications: Notification[]; unread_count: number }> {
  const res = await api.get("/notifications", { params: unread ? { unread: "true" } : {} })
  return res.data
}
export async function markNotificationRead(id: number): Promise<void> {
  await api.post(`/notifications/${id}/read`)
}
export async function markAllNotificationsRead(): Promise<void> {
  await api.post("/notifications/read_all")
}

// --- Weekend arenas ---

export type ArenaState = "waiting" | "playing" | "paused"

export interface ArenaGame {
  id: number
  court: number
  started_at: string
  winner_id: number | null
  player1: PublicUser
  player2: PublicUser
  /** Only on a finished game. */
  sets: [number, number][] | null
}

export interface Arena {
  id: number
  name: string
  city: string
  location: string
  starts_at: string
  ends_at: string
  status: "scheduled" | "running" | "finished"
  courts_count: number
  host: PublicUser
  /** The viewer runs it: start, scores, close. */
  is_host: boolean
  players_count: number
  me: {
    state: ArenaState
    points: number
    wins: number
    losses: number
    /** Two wins in a row: the next win is worth more. */
    on_fire: boolean
    final_place: number | null
    /** Set while on court (detail only). */
    court: number | null
    opponent: PublicUser | null
  } | null
  /** Detail only. */
  standings: { place: number; user: PublicUser; points: number; wins: number; losses: number; on_fire: boolean; state: ArenaState }[] | null
  /** `taken` with no game: somebody the viewer blocked is on that court. */
  courts: { number: number; taken: boolean; game: ArenaGame | null }[] | null
  recent: ArenaGame[] | null
}

export async function listArenas(sport = "tennis"): Promise<Arena[]> {
  const res = await api.get("/arenas", { params: { sport } })
  return res.data.arenas
}

export async function getArena(id: number): Promise<Arena> {
  return (await api.get(`/arenas/${id}`)).data.arena
}

export async function arenaCheckIn(id: number): Promise<Arena> {
  return (await api.post(`/arenas/${id}/check_in`)).data.arena
}

export async function arenaPause(id: number, paused: boolean): Promise<Arena> {
  return (await api.patch(`/arenas/${id}/pause`, { paused })).data.arena
}

// The host's controls.
export async function arenaStart(id: number): Promise<Arena> {
  return (await api.post(`/arenas/${id}/start`)).data.arena
}

export async function arenaFinish(id: number): Promise<Arena> {
  return (await api.post(`/arenas/${id}/finish`)).data.arena
}

export async function arenaResult(id: number, gameId: number, sets: [number, number][]): Promise<Arena> {
  return (await api.post(`/arenas/${id}/games/${gameId}/result`, { sets })).data.arena
}

/** `absentId`: who did not come — they go on a break, the other to the front of the queue. */
export async function arenaCancelGame(id: number, gameId: number, absentId: number): Promise<Arena> {
  return (await api.post(`/arenas/${id}/games/${gameId}/cancel`, { absent_id: absentId })).data.arena
}

export async function arenaPausePlayer(id: number, userId: number, paused: boolean): Promise<Arena> {
  return (await api.patch(`/arenas/${id}/players/${userId}`, { paused })).data.arena
}

/** "6:4 3:6 10:8" → [[6,4],[3,6],[10,8]]; null if it does not read as a score. */
export function parseSets(text: string): [number, number][] | null {
  const parts = text.trim().split(/[\s,;]+/).filter(Boolean)
  if (parts.length === 0) return null
  const sets: [number, number][] = []
  for (const part of parts) {
    const m = part.match(/^(\d{1,2})[:\-–](\d{1,2})$/)
    if (!m) return null
    sets.push([Number(m[1]), Number(m[2])])
  }
  return sets
}

// --- Ladders ---

export interface LadderRung {
  position: number
  user: PublicUser
  /** Null until the rating is calibrated. */
  score: number | null
  provisional: boolean
  /** Set while the player is away: nobody can challenge them, and they keep the place. */
  away_until: string | null
  /** In a ladder challenge that has not ended yet. */
  busy: boolean
  /** Whether the viewer can challenge this player now. */
  can_challenge: boolean
}

export interface Ladder {
  id: number
  name: string
  city: string
  /** How many places up a challenge may reach. */
  reach: number
  sport: Sport
  players_count: number
  me: { position: number; away_until: string | null; open_challenge_id: number | null } | null
  rungs: LadderRung[]
}

export async function listLadders(sport = "tennis"): Promise<Ladder[]> {
  const res = await api.get("/ladders", { params: { sport } })
  return res.data.ladders
}

export async function joinLadder(id: number): Promise<Ladder> {
  const res = await api.post(`/ladders/${id}/rung`)
  return res.data.ladder
}

export async function leaveLadder(id: number): Promise<Ladder> {
  const res = await api.delete(`/ladders/${id}/rung`)
  return res.data.ladder
}

/** `days` 1–30 to go away, 0 to come back. */
export async function setLadderAway(id: number, days: number): Promise<Ladder> {
  const res = await api.patch(`/ladders/${id}/rung`, { rung: { away_days: days } })
  return res.data.ladder
}

/** A challenge on a ladder: the sport is the ladder's; the time is agreed afterwards. */
export async function challengeOnLadder(ladderId: number, opponentId: number): Promise<Challenge> {
  const res = await api.post("/challenges", { challenge: { opponent_id: opponentId, ladder_id: ladderId } })
  return res.data.challenge
}

// --- League ---

export interface LeagueStandingRow {
  place: number
  user: PublicUser
  played: number
  wins: number
  losses: number
  sets_won: number
  sets_lost: number
  games_won: number
  games_lost: number
  points: number
}

export interface LeagueSeason {
  id: number
  name: string
  city: string
  starts_at: string
  /** The last day to play. */
  ends_at: string
  /** When the season is closed and places are fixed. */
  closes_at: string
  status: "registration" | "active" | "finished"
  division_size: number
  entries_count: number
  my_entry: { division_id: number | null; final_place: number | null } | null
  /** Empty until the season starts. */
  divisions: { id: number; name: string; standings: LeagueStandingRow[] }[]
}

export async function listLeagueSeasons(sport = "tennis"): Promise<LeagueSeason[]> {
  const res = await api.get("/league", { params: { sport } })
  return res.data.seasons
}

export async function joinLeagueSeason(id: number): Promise<LeagueSeason> {
  const res = await api.post(`/league/seasons/${id}/entry`)
  return res.data.season
}

export async function leaveLeagueSeason(id: number): Promise<LeagueSeason> {
  const res = await api.delete(`/league/seasons/${id}/entry`)
  return res.data.season
}

/** Set or move the time (and optionally the court) of an agreed game. */
export async function scheduleChallenge(id: number, input: { scheduled_for: string; location?: string | null }): Promise<Challenge> {
  const res = await api.patch(`/challenges/${id}/schedule`, { challenge: input })
  return res.data.challenge
}

/** A link to a confirmed result for WhatsApp or Telegram, and a message to go with it. */
export interface MatchShareLink {
  url: string
  image_url: string
  message: string
}

export async function shareMatch(id: number): Promise<MatchShareLink> {
  const res = await api.post(`/matches/${id}/share`)
  return res.data.share
}

export function whatsappUrl(link: MatchShareLink): string {
  return `https://wa.me/?text=${encodeURIComponent(`${link.message}\n${link.url}`)}`
}

export function telegramUrl(link: MatchShareLink): string {
  return `https://t.me/share/url?url=${encodeURIComponent(link.url)}&text=${encodeURIComponent(link.message)}`
}

// --- Write to the developer ---

export async function getSupport(): Promise<{ available: boolean; contact: PublicUser | null }> {
  const res = await api.get("/support")
  return res.data
}

/** Opens (or reopens) the conversation with the developer; returns its id. */
export async function openSupportConversation(): Promise<number> {
  const res = await api.post("/support/conversation")
  return res.data.conversation.id
}

// --- What's new ---

export interface ChangelogEntry {
  id: number
  date: string
  title: string
  body: string
}

/** In the interface's language, which may differ from the profile's. */
export async function getChangelog(locale?: string): Promise<ChangelogEntry[]> {
  const res = await api.get("/changelog", { params: { locale } })
  return res.data.entries
}

// --- Questions and answers ---

export interface FaqItem {
  id: string
  question: string
  answer: string
}

/** In the interface's language. */
export async function getFaq(locale?: string): Promise<FaqItem[]> {
  const res = await api.get("/faq", { params: { locale } })
  return res.data.questions
}

// --- The year in numbers ---

export interface Recap {
  year: number
  matches: number
  wins?: number
  losses?: number
  /** Null while the rating is still calibrating. */
  rating?: { from: number; to: number; delta: number } | null
  courts?: number
  top_opponent?: { user: PublicUser; matches: number } | null
  longest?: { games: number; score: string; opponent: PublicUser; won: boolean } | null
  best_win?: { gap: number; opponent: PublicUser } | null
}

export async function getRecap(year?: number): Promise<Recap> {
  const res = await api.get("/me/recap", { params: { year } })
  return res.data.recap
}

/** A link to the year in numbers for WhatsApp or Telegram, like a match's. */
export async function shareRecap(year: number): Promise<MatchShareLink> {
  const res = await api.post("/me/recap/share", null, { params: { year } })
  return res.data.share
}

/** A league season in numbers: the same figures as the year, for that season's
 *  matches in your division, and where you stand (final once it is over). */
export interface SeasonRecap extends Omit<Recap, "year"> {
  season: {
    id: number
    name: string
    status: "registration" | "active" | "finished"
    division?: string
    place?: number | null
    players?: number
    points?: number | null
  }
}

export async function getSeasonRecap(seasonId: number): Promise<SeasonRecap> {
  const res = await api.get(`/league/seasons/${seasonId}/recap`)
  return res.data.recap
}

/** Only once the season is over. */
export async function shareSeasonRecap(seasonId: number): Promise<MatchShareLink> {
  const res = await api.post(`/league/seasons/${seasonId}/recap/share`)
  return res.data.share
}

/** "Would you play them again?" — private; a no keeps their postings out of your feed. */
export async function sendMatchFeedback(id: number, again: boolean): Promise<Match> {
  const res = await api.post(`/matches/${id}/feedback`, { again })
  return res.data.match
}

// --- Terms of use and privacy policy ---

export type LegalId = "terms" | "privacy"

export interface LegalDocument {
  id: LegalId
  version: string
  title: string
  sections: { heading: string; paragraphs: string[] }[]
}

export async function getLegal(id: LegalId, locale?: string): Promise<LegalDocument> {
  return (await api.get(`/legal/${id}`, { params: { locale } })).data.document
}

/** Accept the version the player was shown. */
export async function acceptTerms(version: string): Promise<User> {
  return (await api.patch("/me/terms", { version })).data.user
}
