// The value a date picker opens on and keeps.

/** A sensible first offer when the picker opens on nothing: tomorrow evening,
 *  which is when courts in Almaty actually get booked. */
export function defaultWhen(now: Date = new Date()): Date {
  const d = new Date(now)
  d.setDate(d.getDate() + 1)
  d.setHours(19, 0, 0, 0)
  return d
}

/** "Done" keeps what the picker is showing: the value already there, or the one
 *  it opened on if the wheel was never touched. */
export function chosenWhen(value: Date | null, offered: Date): Date {
  return value ?? offered
}
