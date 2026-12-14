// A player's face: the photo, or their initials on a colour picked from the id,
// so the same player keeps the same colour on every screen. The colours are
// light enough for dark ink in both themes. Always round, never stretched:
// the size is fixed on both axes and the box does not shrink in a flex row.
const SWATCHES = ["#9AD1FF", "#FFB38A", "#C9B8FF", "#8EF0C8", "#FFD66B", "#FF9BB5"]

function initials(first?: string | null, last?: string | null, full?: string | null) {
  const a = first?.trim()?.[0] ?? full?.trim()?.[0] ?? "?"
  const b = last?.trim()?.[0] ?? ""
  return (a + b).toUpperCase()
}

export default function Avatar({
  user,
  size = 40,
  className = "",
}: {
  user: { id: number; photo_url?: string | null; first_name?: string | null; last_name?: string | null; full_name?: string | null }
  size?: number
  className?: string
}) {
  const style = { width: size, height: size, fontSize: Math.round(size * 0.36) }
  if (user.photo_url) {
    return <img src={user.photo_url} alt="" style={style} className={`rounded-full object-cover shrink-0 ${className}`} />
  }
  return (
    <span
      aria-hidden="true"
      style={{ ...style, background: SWATCHES[Math.abs(user.id) % SWATCHES.length] }}
      className={`rounded-full shrink-0 inline-flex items-center justify-center font-bold text-[#0B0E13] ${className}`}
    >
      {initials(user.first_name, user.last_name, user.full_name)}
    </span>
  )
}
