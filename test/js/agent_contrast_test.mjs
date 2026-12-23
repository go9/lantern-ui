// Text reaches 4.5:1 with the `beautiful` preset, and on what the agent components add to Lantern's theme.
import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"
import { contrastRgb, mix, over, srgb, themeCss } from "./helpers/color.mjs"

const css = readFileSync(new URL("../../assets/agent/beautiful.css", import.meta.url), "utf8")
// How `code_block` mixes its colors on added and removed lines. axe cannot see all of them.
const code = readFileSync(new URL("../../assets/agent/code_block.css", import.meta.url), "utf8")
const part = (rule) => Number(code.match(rule)[1]) / 100
const line = part(/\[data-kind\] > span \{ color: color-mix\(in srgb, var\(--ink\) (\d+)%/)
const word = part(/\[data-changed\] \{ color: color-mix\(in srgb, var\(--ink\) (\d+)%/)
const marker = part(/background: color-mix\(in srgb, var\(--tint\) (\d+)%/)
const COLOR = /oklch\([^)]+\)/g

for (const [i, name] of ["light", "dark"].entries()) {
  // A token's color in this theme, over `background` when it is see-through.
  const color = (token, background) => {
    const value = css.match(new RegExp(`  --(?:lantern|lui-agent|lui)-${token}: ([^;]+);`))?.[1]
    assert.ok(value, `the preset must set ${token}`)
    const ref = value.match(/^var\(--(?:lantern|lui-agent)-([\w-]+)\)$/)
    if (ref) return color(ref[1], background)
    const picked = value.match(COLOR)[i]
    const alpha = picked.match(/\/ ([\d.]+)\)/)?.[1]
    const solid = srgb(picked.replace(/ \/ [\d.]+\)/, ")"))
    return alpha ? over(solid, Number(alpha), background) : solid
  }
  const check = (text, on, background) => {
    const ratio = contrastRgb(color(text), background)
    assert.ok(ratio >= 4.5, `${name} ${text} on ${on} is ${ratio.toFixed(2)}:1`)
  }
  const GROUNDS = ["surface", "surface-raised", "surface-sunken", "chrome", "inset"]

  test(`beautiful ${name}: text on every surface`, () => {
    for (const text of ["fg", "fg-muted", "fg-subtle", "accent", "accent-text", "success", "warning", "danger"])
      for (const ground of GROUNDS) check(text, ground, color(ground))
  })

  test(`beautiful ${name}: grey text on hovered and selected rows`, () => {
    for (const text of ["fg", "fg-muted", "fg-subtle", "accent", "success"])
      check(text, "surface-hover", color("surface-hover"))
    for (const text of ["fg", "fg-muted"]) check(text, "hover-strong", color("hover-strong"))
    for (const text of ["fg", "fg-muted", "accent"])
      check(text, "accent-soft", color("accent-soft", color("surface-raised")))
  })

  test(`beautiful ${name}: text and placeholder in a field`, () => {
    for (const ground of ["surface", "surface-raised"])
      for (const text of ["fg", "fg-muted"]) check(text, `a field on ${ground}`, color("field-bg", color(ground)))
  })

  test(`beautiful ${name}: colored text on its tint, and chart lines`, () => {
    for (const ground of ["surface", "surface-raised"]) {
      const on = color(ground)
      for (const tone of ["success", "warning", "danger", "info"])
        check(tone, `its tint on ${ground}`, color(`tone-${tone}-bg`, on))
      check("accent-text", `the accent tint on ${ground}`, color("accent-soft", on))
      for (const line of [1, 2, 3, 4, 5, 6]) {
        const ratio = contrastRgb(color(`chart-${line}`), on)
        assert.ok(ratio >= 3, `${name} chart-${line} on ${ground} is ${ratio.toFixed(2)}:1`)
      }
    }
  })

  test(`beautiful ${name}: code on added and removed lines`, () => {
    for (const tone of ["success", "danger"]) {
      const tint = color(`tone-${tone}-bg`, color("surface-raised"))
      check(tone, "its line", tint)
      for (const ink of ["fg-muted", "fg", "accent-text", "warning", "fg-subtle"])
        for (const [what, share, ground] of [["line", line, tint], ["word", word, over(color(tone), marker, tint)]]) {
          const ratio = contrastRgb(over(color(ink), share, color("fg")), ground)
          assert.ok(ratio >= 4.5, `${name} ${ink} on a ${tone} ${what} is ${ratio.toFixed(2)}:1`)
        }
    }
  })

  test(`beautiful ${name}: text on solid fills`, () => {
    for (const fill of ["primary", "secondary", "accent", "success", "warning", "danger", "info"])
      check(`${fill}-fg`, fill, color(fill))
  })
}

for (const selector of [":root", ".dark"]) {
  test(`${selector}: text on a hovered button and in a hovered row`, () => {
    const body = themeCss.slice(themeCss.indexOf(`${selector} {`))
    const token = (name) =>
      body.match(new RegExp(`--lantern-${name}:\\s*([^;]+);`))[1].match(/#[0-9a-f]{6}|oklch\([\d.]+ [\d.]+ [\d.]+\)/gi).at(-1)
    const check = (what, text, ground) => {
      const ratio = contrastRgb(text, ground)
      assert.ok(ratio >= 4.5, `${selector} ${what} is ${ratio.toFixed(2)}:1`)
    }
    // --lui-agent-hover-strong in base.css, and the hovered `del` in thinking.css
    check("fg-muted on hover-strong", srgb(token("fg-muted")), mix(token("surface-hover"), 95, token("fg")))
    check("removed lines", mix(token("danger"), 80, token("fg")), srgb(token("surface-hover")))
    check("added lines", srgb(token("success")), srgb(token("surface-hover")))
  })

  test(`${selector}: code on added and removed lines`, () => {
    const base = readFileSync(new URL("../../assets/agent/base.css", import.meta.url), "utf8")
    const body = themeCss.slice(themeCss.indexOf(`${selector} {`))
    const token = (name) =>
      srgb(body.match(new RegExp(`--lantern-${name}:\\s*([^;]+);`))[1].match(/#[0-9a-f]{6}|oklch\([\d.]+ [\d.]+ [\d.]+\)/gi).at(-1))
    for (const [name, tone] of [["added", "success"], ["removed", "danger"]]) {
      const share = base.match(new RegExp(`--lui-agent-${name}: var\\(--lantern-tone-${tone}-bg, color-mix\\(in srgb, var\\(--lantern-${tone}\\) (\\d+)%, transparent\\)\\)`))
      assert.ok(share, `a look without tone colors still needs a color for ${name} lines`)
      const tint = over(token(tone), Number(share[1]) / 100, token("surface-raised"))
      const check = (what, text, ground) => {
        const ratio = contrastRgb(text, ground)
        assert.ok(ratio >= 4.5, `${selector} ${what} on an ${name} line is ${ratio.toFixed(2)}:1`)
      }
      check("number", token(tone), tint)
      for (const ink of ["fg-muted", "fg", "accent", "warning", "fg-subtle"]) {
        check(ink, over(token(ink), line, token("fg")), tint)
        check(`${ink} word`, over(token(ink), word, token("fg")), over(token(tone), marker, tint))
      }
    }
  })
}
