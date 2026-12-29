// The marks of a time axis: which times get one, and how each reads. For gantt/1 and time_strip/1.

const HOUR = 3600
const DAY = 86400
export const STEPS = [300, 900, 1800, HOUR, 3 * HOUR, 6 * HOUR, 12 * HOUR, DAY, 2 * DAY, 7 * DAY, 14 * DAY, 30 * DAY, 90 * DAY, 365 * DAY]
export const LABEL_WIDTH = 64

export const clamp = (n, low, high) => Math.max(low, Math.min(high, n))

// Ticks at round local times, far enough apart to read. `epoch` and `offset` are in seconds.
export const ticksOf = ({ a, s }, width, epoch, offset, steps = STEPS) => {
  const step = steps.find((step) => (step / s) * width >= LABEL_WIDTH) ?? steps.at(-1)
  const local = epoch - offset
  const first = Math.ceil((a + local) / step) * step - local
  return { step, at: Array.from({ length: Math.max(0, Math.floor((a + s - first) / step) + 1) }, (_, i) => first + i * step) }
}

// "14:00" or "2 PM", or with `days` the day where one starts. `at` is a Unix time.
export const clock = (el, at, step, days = true) => {
  const date = new Date(at * 1000)
  const day = step >= DAY || (days && !date.getHours() && !date.getMinutes() && !date.getSeconds())
  const lang = el.closest("[lang]")?.lang || "en"
  const whole = step >= HOUR && !(date.getMinutes() || date.getSeconds()) && new Intl.DateTimeFormat(lang, { hour: "numeric" }).resolvedOptions().hour12
  const time = { hour: "numeric", minute: whole ? undefined : "2-digit", second: step < 60 ? "2-digit" : undefined }
  return new Intl.DateTimeFormat(lang, day ? { month: "short", day: "numeric" } : time).format(date)
}
