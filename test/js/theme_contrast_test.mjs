// WCAG AA contract for the default theme's shipped fallbacks: text-bearing
// tokens must reach 4.5:1 on every surface they sit on. Hosts that supply
// their own `--primary`, `--warning`, `--foreground-softest`, … override
// these fallbacks and own their contrast (see CHANGELOG).
import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"
import { contrast, contrastRgb, mix, over, srgb, themeCss as css } from "./helpers/color.mjs"

const components = readFileSync(new URL("../../assets/css/lantern_ui.css", import.meta.url), "utf8")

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
  "system dark": block(':root:not(.light):where(:not([data-lantern-theme="shadcn"], [data-lantern-theme="beautiful"], [data-lantern-theme="ember"]))').replace(/^/, ""),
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

  test(`${name}: text on a solid fill reaches 4.5:1`, () => {
    for (const color of ["accent", "danger", "success", "warning", "info"]) {
      const ratio = contrast(literal(body, `--lantern-${color}-fg`), literal(body, `--lantern-${color}`))
      assert.ok(ratio >= 4.5, `${name} ${color}-fg on ${color} is ${ratio.toFixed(2)}:1`)
    }
  })

  test(`${name}: grey text reaches 4.5:1 on a hovered and on a selected row`, () => {
    const accent = literal(body, "--lantern-accent")
    const tint = body.match(/--lantern-accent-soft:.*?(\d+)%, transparent/)[1] / 100
    for (const token of ["fg-muted", "fg-subtle"]) {
      const text = literal(body, `--lantern-${token}`)
      const hovered = contrast(text, literal(body, "--lantern-surface-hover"))
      assert.ok(hovered >= 4.5, `${name} ${token} on a hovered row is ${hovered.toFixed(2)}:1`)
      for (const surface of ["surface", "surface-raised"]) {
        const row = over(srgb(accent), tint, srgb(literal(body, `--lantern-${surface}`)))
        const ratio = contrastRgb(srgb(text), row)
        assert.ok(ratio >= 4.5, `${name} ${token} on a selected row over ${surface} is ${ratio.toFixed(2)}:1`)
      }
    }
  })

  test(`${name}: the count in the open tab reaches 4.5:1`, () => {
    const share = Number(components.match(/lui-tab-active \.lui-badge.*?var\(--lantern-accent\) (\d+)%/)[1])
    const ratio = contrastRgb(mix(literal(body, "--lantern-accent"), share, literal(body, "--lantern-fg")), srgb(literal(body, "--lantern-surface-sunken")))
    assert.ok(ratio >= 4.5, `${name} is ${ratio.toFixed(2)}:1`)
  })

  test(`${name}: a soft badge reaches 4.5:1 on every surface`, () => {
    const share = Number(components.match(/color: color-mix\(in oklab, var\(--lui-badge-c\) (\d+)%/)[1])
    for (const color of ["primary", "accent", "info", "danger", "success", "warning", "promo"]) {
      const value = literal(body, `--lantern-${color}`)
      const badge = components.match(new RegExp(`\\.lui-badge\\[data-color="${color}"\\] .*`))[0]
      const tint = (color === "accent" ? body.match(/--lantern-accent-soft:.*?(\d+)%/) : badge.match(/-soft: .*?(\d+)%, transparent/))[1] / 100
      for (const surface of [...SURFACES, "surface-hover"]) {
        const background = over(srgb(value), tint, srgb(literal(body, `--lantern-${surface}`)))
        const ratio = contrastRgb(mix(value, share, literal(body, "--lantern-fg")), background)
        assert.ok(ratio >= 4.5, `${name} ${color} badge over ${surface} is ${ratio.toFixed(2)}:1`)
      }
    }
  })

  test(`${name}: solid badge text reaches 4.5:1 on its fill`, () => {
    for (const color of ["primary", "accent", "info", "danger", "success", "warning"]) {
      const ratio = contrast(literal(body, `--lantern-${color}-fg`), literal(body, `--lantern-${color}`))
      assert.ok(ratio >= 4.5, `${name} solid ${color} badge is ${ratio.toFixed(2)}:1`)
    }
    const promo = contrast(literal(body, "--lantern-surface-raised"), literal(body, "--lantern-promo"))
    assert.ok(promo >= 4.5, `${name} solid promo badge is ${promo.toFixed(2)}:1`)
  })

  test(`${name}: native controls and scrollbars follow the theme`, () => {
    assert.match(body, new RegExp(`color-scheme: ${name.includes("dark") ? "dark" : "light"};`))
  })

  test(`${name}: button text in its own color reaches 4.5:1 on its tint`, () => {
    // The shares the stylesheet mixes: text with the text color, tint with the surface.
    const share = (rule) => Number(components.match(rule)[1])
    const text = share(/--lui-c-text: color-mix\(in oklab, var\(--lui-c\) (\d+)%/)
    const tint = share(/\[data-variant="soft"\]:hover \{\s*background: color-mix\(in oklab, var\(--lui-c\) (\d+)%/)
    for (const token of ["accent", "danger", "success", "warning", "info"]) {
      const color = literal(body, `--lantern-${token}`)
      for (const surface of SURFACES) {
        const background = over(srgb(color), tint / 100, srgb(literal(body, `--lantern-${surface}`)))
        const ratio = contrastRgb(mix(color, text, literal(body, "--lantern-fg")), background)
        assert.ok(ratio >= 4.5, `${name} ${token} text on its tint over ${surface} is ${ratio.toFixed(2)}:1`)
      }
    }
  })
}

test("shadcn preset: grey and red text reach 4.5:1 on its surfaces", () => {
  const presets = {
    light: block('[data-lantern-theme="shadcn"]'),
    dark: block('.dark[data-lantern-theme="shadcn"],\n[data-lantern-theme="shadcn"].dark,\n.dark [data-lantern-theme="shadcn"],\n[data-lantern-theme="shadcn"] .dark'),
  }
  for (const [name, body] of Object.entries(presets)) {
    const at = (text, background) => {
      const ratio = contrast(literal(body, text), literal(body, background))
      assert.ok(ratio >= 4.5, `${name} preset ${text} on ${background} is ${ratio.toFixed(2)}:1`)
    }
    for (const background of ["--background", "--card", "--muted"]) {
      at("--muted-foreground", background)
      at("--destructive", background)
    }
    at("--destructive-foreground", "--destructive")
    const tint = body.match(/--lantern-accent-soft:.*?(\d+)%/)[1] / 100
    const row = over(srgb(literal(body, "--primary")), tint, srgb(literal(body, "--card")))
    const selected = contrastRgb(srgb(literal(body, "--muted-foreground")), row)
    assert.ok(selected >= 4.5, `${name} preset grey on a selected row is ${selected.toFixed(2)}:1`)
  }
})

// An undeclared name falls back to the inherited color: a black key had black text.
test("every color the components read without a fallback is declared", () => {
  const read = [...components.matchAll(/(?:^|[\s;{])(?:color|background|fill|stroke):[^;}]*?var\((--lantern-[\w-]+)\)/gm)]
  const missing = read.map((m) => m[1]).filter((token) => !`${css}${components}`.includes(`${token}:`))
  assert.deepEqual([...new Set(missing)], [])
})
