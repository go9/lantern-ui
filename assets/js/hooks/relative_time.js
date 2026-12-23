// relative_time/1: keeps "3 min ago" right while the page is open, in the reader's own language
// and time zone. The server renders the same words in English and UTC.

const UNITS = [
  ["year", 31536000],
  ["month", 2592000],
  ["day", 86400],
  ["hour", 3600],
  ["minute", 60],
]

export const relativeTime = (seconds, lang = "en") => {
  const [unit, size] = UNITS.find(([, size]) => Math.abs(seconds) >= size) || ["second", Infinity]
  const numeric = size === Infinity ? "auto" : "always" // "now", but never "yesterday"
  return new Intl.RelativeTimeFormat(lang, { style: "short", numeric })
    .format(Math.trunc(seconds / size), unit)
    .replace(".", "")
}

const FORMATS = {
  date: { dateStyle: "medium" },
  time: { timeStyle: "medium" },
  full: { dateStyle: "medium", timeStyle: "medium" },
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

export const LanternRelativeTime = {
  mounted() {
    shown.add(this)
    timer ??= setInterval(() => shown.forEach((hook) => hook.updated()), 15000)
    this.updated()
  },

  // Also after a patch, which puts the words of the server back.
  updated() {
    const date = new Date(this.el.dateTime)
    const lang = this.el.closest("[lang]")?.lang || "en"
    const full = new Intl.DateTimeFormat(lang, { dateStyle: "long", timeStyle: "short" }).format(date)
    const { format } = this.el.dataset
    const relative = !format || format === "relative"
    const text = relative
      ? relativeTime((date - Date.now()) / 1000, lang)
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
