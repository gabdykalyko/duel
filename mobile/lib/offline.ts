// What a screen showed last time, for when there is no connection: JSON files
// in the app's cache directory (not backed up, the system may clear it).
//
// It is one player's data — games, chats, their own profile with the phone —
// so it goes whenever the token changes (lib/session.ts): sign-out, a deleted
// account, a session the API ended, another account signing in.
import { Directory, File, Paths } from "expo-file-system"

const folder = () => new Directory(Paths.cache, "offline")

// Bumped by every clear: a request that began for the previous player must not
// leave its answer behind.
let epoch = 0

export function cacheEpoch(): number {
  return epoch
}

export function readCache<T>(key: string): T | null {
  try {
    const file = new File(folder(), `${key}.json`)
    return file.exists ? (JSON.parse(file.textSync()) as T) : null
  } catch {
    return null
  }
}

/** Keeps what a screen has just loaded. `asked` is cacheEpoch() from before the
 *  request went out. */
export async function writeCache(key: string, value: unknown, asked: number = epoch): Promise<void> {
  if (asked !== epoch) return
  try {
    folder().create({ intermediates: true, idempotent: true })
    const file = new File(folder(), `${key}.json`)
    await file.write(JSON.stringify(value))
    // Signed out while it was being written.
    if (asked !== epoch) file.delete()
  } catch {
    // A full disk costs the offline copy, nothing else.
  }
}

export function clearCache(): void {
  epoch += 1
  try {
    if (folder().exists) folder().delete()
  } catch {
    // Nothing to do; the next clear tries again.
  }
}
