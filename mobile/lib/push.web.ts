// The web build has no push: the bell and the Chats badge are its signal, and
// the Telegram bot is the second channel (STANDARDS §8). Same calls as
// push.ts, doing nothing.
export async function registerThisDevice(_channelName: string, _locale: string) {}
export async function unregisterThisDevice() {}
export function onPushTapped(_open: (url: string) => void): () => void {
  return () => {}
}
