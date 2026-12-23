// The Tailwind token layer: names point at tokens that exist, and text pairs
// reach 4.5:1 in light and dark. Values are resolved the way a browser would.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import test from "node:test"
import { contrastRgb, srgb, themeCss } from "./helpers/color.mjs"

const read = (file) => readFileSync(new URL(`../../priv/static/${file}`, import.meta.url), "utf8")
const layer = read("lantern_ui_tailwind.css").replace(/\/\*[\s\S]*?\*\//g, "")

const body = (css, selector) => css.slice(css.indexOf(`${selector} {`)).split("{")[1].split("}")[0]
const decls = (css) => Object.fromEntries([...css.matchAll(/(--[\w-]+):\s*([^;]+);/g)].map((m) => [m[1], m[2]]))
const host = decls(layer.slice(0, layer.indexOf("@theme")))
const names = decls(layer.slice(layer.indexOf("@theme")))
const root = decls(body(themeCss, ":root"))
const themes = { light: { ...root, ...host }, dark: { ...root, ...decls(body(themeCss, ".dark")), ...host } }

// Split on commas outside parentheses.
const args = (text) => [...text.matchAll(/(?:[^,()]|\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\))+/g)].map((m) => m[0].trim())
const call = (value, fn) => value.startsWith(`${fn}(`) && args(value.slice(fn.length + 1, -1))

const toLab = (rgb) => {
  const [r, g, b] = rgb.map((v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4))
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s]
}
const fromLab = ([L, a, b]) => srgb(`oklch(${L.toFixed(6)} ${Math.hypot(a, b).toFixed(6)} ${(((Math.atan2(b, a) * 180) / Math.PI + 360) % 360).toFixed(4)})`)

// -> { rgb, alpha }
const color = (value, mode, seen = []) => {
  let parts
  if ((parts = call(value, "var"))) {
    const [name, fallback] = parts
    assert.ok(!seen.includes(name), `${name} is defined in terms of itself`)
    const next = names[name] ?? themes[mode][name] ?? fallback
    assert.ok(next, `${name} is not declared`)
    return color(next, mode, [...seen, name])
  }
  if ((parts = call(value, "light-dark"))) return color(parts[mode === "light" ? 0 : 1], mode, seen)
  if ((parts = call(value, "color-mix"))) {
    const [, first, percent] = parts[1].match(/^(.*) (\d+)%$/)
    const a = color(first, mode, seen)
    if (parts[2] === "transparent") return { rgb: a.rgb, alpha: percent / 100 }
    const [p, q] = [toLab(a.rgb), toLab(color(parts[2], mode, seen).rgb)]
    return { rgb: fromLab(p.map((v, i) => v * (percent / 100) + q[i] * (1 - percent / 100))), alpha: 1 }
  }
  return { rgb: srgb(value), alpha: 1 }
}

const find = (family, name) => names[`--${family}-color-${name}`] ?? names[`--color-${name}`] ?? assert.fail(`${family}: ${name}`)
const ratio = (text, fill, surface, mode) => {
  const under = color(find("background", surface), mode).rgb
  const [name, percent = 100] = fill.split("/") // `danger/15`, as in the class
  const over = color(find("background", name), mode)
  over.alpha *= percent / 100
  return contrastRgb(color(find("text", text), mode).rgb, over.rgb.map((v, i) => v * over.alpha + under[i] * (1 - over.alpha)))
}

const STATUS = ["danger", "success", "warning", "info"]
const READING = ["foreground", "foreground-soft", "foreground-softer", "foreground-softest", "muted-foreground", "muted", "accent", "primary", ...STATUS, "warning-foreground", "primary-hover", "danger-hover", "success-hover"]
const SURFACES = ["base", "background", "surface", "card", "overlay", "muted", "accent", "input", "background-input"]

for (const mode of ["light", "dark"]) {
  test(`${mode}: every utility points at declared tokens`, () => {
    for (const name of Object.keys(names).filter((n) => /color-/.test(n))) color(`var(${name})`, mode)
    for (const value of Object.values(names)) for (const [, token] of value.matchAll(/^var\((--[\w-]+)\)$/g)) assert.ok(themes[mode][token], token)
  })

  test(`${mode}: text pairs reach 4.5:1`, (t) => {
    const pairs = [
      ...READING.flatMap((text) => SURFACES.map((surface) => [text, surface, surface])),
      ...["base", "card", "muted"].flatMap((surface) => STATUS.map((s) => [`foreground-${s}-soft`, `${s}-soft`, surface])),
      ...["base", "card"].flatMap((surface) => STATUS.map((s) => [s, `${s}/15`, surface])),
      ["warning-foreground", "warning-soft", "base"],
      ["primary-foreground", "primary", "base"],
      ["foreground-primary", "primary", "base"],
      ["card", "foreground", "base"],
    ]
    const low = {}
    for (const [text, fill, surface] of pairs) {
      const value = ratio(text, fill, surface, mode)
      const key = fill === surface ? `text-${text}` : `text-${text} on bg-${fill}`
      if (!(low[key]?.value < value)) low[key] = { value, surface }
    }
    for (const [key, { value, surface }] of Object.entries(low)) t.diagnostic(`${key}: ${value.toFixed(2)}:1 (lowest, on bg-${surface})`)
    const failed = Object.entries(low).filter(([, { value }]) => value < 4.5).map(([key, { value }]) => `${key} ${value.toFixed(2)}`)
    assert.deepEqual(failed, [])
  })
}

test("status borders equal the alert's border", () => {
  const alert = body(readFileSync(new URL("../../assets/css/lantern_ui.css", import.meta.url), "utf8"), ".lui-alert").match(/border: 1px solid ([^;]+);/)[1]
  for (const s of STATUS) assert.equal(names[`--border-color-${s}`], alert.replace("--lui-alert-c", `--lantern-${s}`))
})

test("the deprecated file only imports the new one", () => {
  assert.equal(read("lantern_ui_compat.css").replace(/\/\*.*?\*\/\s*/g, "").trim(), '@import "./lantern_ui_tailwind.css";')
})
