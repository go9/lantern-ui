// The `ember` preset: text reaches 4.5:1, marks 3:1, and it changes nothing for who did not ask for it.
import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"
import { contrastRgb, srgb } from "./helpers/color.mjs"

const read = (path) => readFileSync(new URL(`../../${path}`, import.meta.url), "utf8")
const css = read("assets/css/ember.css")
const known = read("assets/css/lantern_ui.css") + read("assets/css/lantern_ui_theme.css")

for (const [i, name] of ["light", "dark"].entries()) {
  const color = (token) => {
    const value = css.match(new RegExp(`  --(?:lantern|lui)-${token}: ([^;]+);`))?.[1]
    assert.ok(value, `the preset must set ${token}`)
    const ref = value.match(/^var\(--(?:lantern|lui)-([\w-]+)\)$/)
    if (ref) return color(ref[1])
    const found = value.match(/oklch\([^)]+\)/g)
    return srgb(found[i] ?? found[0])
  }
  const reaches = (least, text, on) => {
    const ratio = contrastRgb(color(text), color(on))
    assert.ok(ratio >= least, `${name} ${text} on ${on} is ${ratio.toFixed(2)}:1`)
  }

  test(`ember ${name}: text on every surface, hovered and chosen`, () => {
    for (const on of ["surface", "surface-raised", "surface-hover"])
      for (const text of ["fg", "fg-muted", "accent", "accent-text", "success", "warning", "danger", "info"]) reaches(4.5, text, on)
    for (const text of ["fg", "fg-muted"]) reaches(4.5, text, "accent-soft")
  })

  test(`ember ${name}: words on what is filled`, () => {
    for (const fill of ["primary", "secondary", "accent", "success", "warning", "danger", "info"]) reaches(4.5, `${fill}-fg`, fill)
    for (const tone of ["success", "warning", "danger"]) reaches(4.5, tone, `tone-${tone}-bg`)
  })

  test(`ember ${name}: marks and the ring of the focus`, () => {
    for (const on of ["surface", "surface-raised"])
      for (const mark of ["success-fill", "danger-fill", "info", "ring"]) reaches(3, mark, on)
  })
}

test("every rule is for the theme only", () => {
  const rules = css.replace(/\/\*[\s\S]*?\*\//g, "")
  let depth = 0
  for (const line of rules.split("\n")) {
    if (depth === 0 && line.trim() && !/^(@|\}|\[data-lantern-theme="ember"\]|\.dark\[data-lantern-theme="ember"\]|\.lui-app:is\(\[data-lantern-theme="ember"\])/.test(line)) assert.fail(line)
    depth += line.split("{").length - line.split("}").length
    if (line.startsWith("@layer components {")) depth = 0
  }
  assert.equal(depth, -1)
})

test("nothing that no component reads", () => {
  for (const [, token] of css.matchAll(/^\s+(--lui-(?!agent-)[\w-]+):/gm)) assert.ok((known + css).includes(`var(${token}`), `nothing reads ${token}`)
})
