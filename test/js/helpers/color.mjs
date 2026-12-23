// Colour maths and theme text shared by the contrast tests.
import { readFileSync } from "node:fs"

const raw = readFileSync(new URL("../../../priv/static/lantern_ui_theme.css", import.meta.url), "utf8")

// The theme with its palette (`--lantern-light-*` / `--lantern-dark-*`) written back in place.
export const themeCss = raw.replace(/var\((--lantern-(?:light|dark)-[\w-]+)\)/g, (_, token) =>
  raw.match(new RegExp(`${token}: ([^;]+);`))[1])

export const srgb = (value) => {
  if (value.startsWith("#")) return value.match(/[0-9a-f]{2}/gi).map((c) => parseInt(c, 16) / 255)
  const [L, C, H] = value.match(/oklch\(([\d.]+) ([\d.]+) ([\d.]+)\)/).slice(1).map(Number)
  const a = C * Math.cos((H * Math.PI) / 180)
  const b = C * Math.sin((H * Math.PI) / 180)
  const l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
  const m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
  const s = (L - 0.0894841775 * a - 1.291485548 * b) ** 3
  return [
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
  ].map((v) => {
    v = Math.min(1, Math.max(0, v))
    return v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055
  })
}

const toLinear = (v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)

const oklab = (rgb) => {
  const [r, g, b] = rgb.map(toLinear)
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [
    0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s,
  ]
}

// `color-mix(in oklab, a p%, b)`, and a color at `alpha` over a background.
export const mix = (a, p, b) => {
  const [x, y] = [oklab(srgb(a)), oklab(srgb(b))]
  const [L, A, B] = x.map((v, i) => (v * p + y[i] * (100 - p)) / 100)
  return srgb(`oklch(${L} ${Math.hypot(A, B).toFixed(6)} ${((Math.atan2(B, A) * 180) / Math.PI + 360) % 360})`)
}
export const over = (color, alpha, background) =>
  color.map((v, i) => v * alpha + background[i] * (1 - alpha))

const luminanceRgb = (rgb) => {
  const [r, g, b] = rgb.map(toLinear)
  return 0.2126 * r + 0.7152 * g + 0.0722 * b
}

export const contrastRgb = (a, b) => {
  const [hi, lo] = [luminanceRgb(a), luminanceRgb(b)].sort((x, y) => y - x)
  return (hi + 0.05) / (lo + 0.05)
}

export const contrast = (a, b) => contrastRgb(srgb(a), srgb(b))
