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
