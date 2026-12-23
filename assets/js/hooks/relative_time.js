// relative_time/1: keeps "3 min ago" right while the page is open, in the reader's own language
// and time zone. The server renders the same words in English and UTC.

const UNITS = [
  ["year", 31536000],
  ["month", 2592000],
  ["day", 86400],
  ["hour", 3600],
  ["minute", 60],
]

export const relativeTime = (seconds, lang = "en", style = "short") => {
  const [unit, size] = UNITS.find(([, size]) => Math.abs(seconds) >= size) || ["second", Infinity]
  const numeric = size === Infinity ? "auto" : "always" // "now", but never "yesterday"
  return new Intl.RelativeTimeFormat(lang, { style, numeric })
    .format(Math.trunc(seconds / size), unit)
    .replace(".", "")
}

// "12s", "3m 4s", "1h 4m" or "2d 3h": the two largest units.
export const elapsed = (seconds, lang = "en") => {
  const s = Math.max(0, Math.trunc(seconds))
  const [days, hours, minutes] = [Math.trunc(s / 86400), Math.trunc(s / 3600) % 24, Math.trunc(s / 60) % 60]
  const parts = days ? { days, hours } : hours ? { hours, minutes } : minutes ? { minutes, seconds: s % 60 } : { seconds: s }
  if (!Intl.DurationFormat) return Object.entries(parts).map(([unit, n]) => n + unit[0]).join(" ")
  // Zero shows too, so the text keeps its two units.
  const always = Object.fromEntries(Object.keys(parts).map((unit) => [`${unit}Display`, "always"]))
  return new Intl.DurationFormat(lang, { style: "narrow", ...always }).format(parts)
}

const FORMATS = {
  date: { dateStyle: "medium" },
  time: { timeStyle: "medium" },
  full: { dateStyle: "medium", timeStyle: "medium" },
  numeric: {},
  numeric_full: { year: "numeric", month: "numeric", day: "numeric", hour: "numeric", minute: "numeric", second: "numeric" },
}

// "Dec 23, 3:41 AM", with the year when it is another one.
const shortStamp = (date) => ({
  month: "short",
  day: "numeric",
  hour: "numeric",
  minute: "2-digit",
  ...(date.getFullYear() !== new Date().getFullYear() && { year: "numeric" }),
})

const shown = new Set()
let timer
let ticks = 0

// Every second for a time that counts, and every 15 seconds for the others.
const tick = () => {
  ticks++
  shown.forEach((hook) => {
    const { format, until } = hook.el.dataset
    if (format === "elapsed" ? !until : ticks % 15 === 0) hook.updated()
  })
}

export const LanternRelativeTime = {
  mounted() {
    shown.add(this)
    timer ??= setInterval(tick, 1000)
    this.updated()
  },

  // Also after a patch, which puts the words of the server back.
  updated() {
    const date = new Date(this.el.dateTime)
    const lang = this.el.closest("[lang]")?.lang || "en"
    const full = new Intl.DateTimeFormat(lang, { dateStyle: "long", timeStyle: "short" }).format(date)
    const { format, until } = this.el.dataset
    const relative = !format || format === "relative" || format === "short"
    const text = relative
      ? relativeTime((date - Date.now()) / 1000, lang, format === "short" ? "narrow" : "short")
      : format === "elapsed" ? elapsed(((until ? new Date(until) : Date.now()) - date) / 1000, lang)
      : new Intl.DateTimeFormat(lang, FORMATS[format] ?? shortStamp(date)).format(date)
    if (this.el.firstChild.data !== text) this.el.firstChild.data = text
    this.el.title = full
    if (relative) this.el.lastElementChild.textContent = `, ${full}`
  },

  destroyed() {
    shown.delete(this)
    if (shown.size) return
    clearInterval(timer)
    timer = undefined
  },
}
