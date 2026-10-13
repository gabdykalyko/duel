/** The picked date and slot as one ISO timestamp, or null until both are set. */
export function combineWhen(date: Date | undefined, time: string): string | null {
  if (!date || !time) return null
  const [h, m] = time.split(":").map(Number)
  const when = new Date(date)
  when.setHours(h, m, 0, 0)
  return when.toISOString()
}
