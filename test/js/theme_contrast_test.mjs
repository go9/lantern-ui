// WCAG AA contract for the default theme's shipped fallbacks: text-bearing
// tokens must reach 4.5:1 on every surface they sit on. Hosts that supply
// their own `--primary`, `--warning`, `--foreground-softest`, … override
// these fallbacks and own their contrast (see CHANGELOG).
import assert from "node:assert/strict"
import test from "node:test"
import { contrast, themeCss as css } from "./helpers/color.mjs"

// Body of the first rule whose selector line starts with `selector {`.
const block = (selector) => {
  const start = css.indexOf(`${selector} {`)
  assert.notEqual(start, -1, `theme CSS must declare ${selector}`)
  return css.slice(css.indexOf("{", start) + 1, css.indexOf("\n}", start))
}

// Last literal colour in `--token: var(--host, … literal)` or `--token: literal`.
const literal = (body, token) => {
  const line = body.match(new RegExp(`${token}:\\s*([^;]+);`))
  assert.ok(line, `${token} must be declared`)
  const found = line[1].match(/#[0-9a-f]{6}|oklch\([\d.]+ [\d.]+ [\d.]+\)/gi)
  assert.ok(found, `${token} must keep a literal fallback`)
  return found.at(-1)
}

const TEXT = ["fg", "fg-muted", "fg-subtle", "accent", "danger", "success", "warning", "info"]
const SURFACES = ["surface", "surface-raised", "surface-sunken"]

const themes = {
  light: block(":root"),
  ".light": block(".light"),
  dark: block(".dark"),
  "system dark": block(':root:not(.light):where(:not([data-lantern-theme="shadcn"]))').replace(/^/, ""),
}

for (const [name, body] of Object.entries(themes)) {
  test(`${name}: text tokens reach 4.5:1 on every surface`, () => {
    for (const token of TEXT) {
      for (const surface of SURFACES) {
        const ratio = contrast(literal(body, `--lantern-${token}`), literal(body, `--lantern-${surface}`))
        assert.ok(ratio >= 4.5, `${name} --lantern-${token} on --lantern-${surface} is ${ratio.toFixed(2)}:1`)
      }
    }
  })

  test(`${name}: accent-fg on accent reaches 4.5:1`, () => {
    const ratio = contrast(literal(body, "--lantern-accent-fg"), literal(body, "--lantern-accent"))
    assert.ok(ratio >= 4.5, `${name} accent-fg on accent is ${ratio.toFixed(2)}:1`)
  })
}

test("shadcn preset: subtle text reaches 4.5:1 on its surfaces", () => {
  const light = block('[data-lantern-theme="shadcn"]')
  const subtle = literal(light, "--lantern-fg-subtle")
  for (const token of ["--background", "--muted"]) {
    const ratio = contrast(subtle, literal(light, token))
    assert.ok(ratio >= 4.5, `light preset subtle on ${token} is ${ratio.toFixed(2)}:1`)
  }
  const dark = block('.dark[data-lantern-theme="shadcn"],\n[data-lantern-theme="shadcn"].dark,\n.dark [data-lantern-theme="shadcn"],\n[data-lantern-theme="shadcn"] .dark')
  const darkSubtle = literal(dark, "--lantern-fg-subtle")
  for (const token of ["--background", "--muted"]) {
    const ratio = contrast(darkSubtle, literal(dark, token))
    assert.ok(ratio >= 4.5, `dark preset subtle on ${token} is ${ratio.toFixed(2)}:1`)
  }
})
