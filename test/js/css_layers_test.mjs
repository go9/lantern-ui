// A class that an app puts on a component has to win, and Tailwind's classes are in a layer.
// So our rules are in a lower one; only tokens are outside, where they are as strong as the app's.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import test from "node:test"
import { JSDOM } from "jsdom"

const guide = readFileSync(new URL("../../docs/UPGRADING.md", import.meta.url), "utf8")
const SAFELIST = new RegExp(guide.match(/safelist: \[\{ pattern: \/(.+)\/ \}\]/)[1])

for (const file of ["lantern_ui.css", "lantern_ui_theme.css", "lantern_ui_agent.css", "lantern_ui_preset_beautiful.css", "lantern_ui_preset_ember.css", "lantern_ui_preset_app.css"]) {
  test(`${file}: every rule for a component is in the components layer, and the safelist for Tailwind 3 keeps it`, () => {
    const css = readFileSync(new URL(`../../priv/static/${file}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "")
    const around = []
    const outside = []
    const broad = []
    // Tailwind 3 drops what is in this layer when none of its classes is in use or in the safelist.
    const dropped = []
    let start = 0
    for (let i = 0; i < css.length; i++) {
      if (css[i] === ";") start = i + 1
      if (css[i] === "}") {
        around.pop()
        start = i + 1
      }
      if (css[i] !== "{") continue
      const head = css.slice(start, i).trim()
      const selector = [...around, head].join(" ")
      if (/:has\(.*[ >](?:\*|:(?:first-child|last-child)|:not\([^()]*\))(?::not\([^()]*\))?$/.test(selector)) broad.push(head)
      if (/\.lui-/.test(head) && !around.includes("@layer components")) outside.push(head.slice(0, 80))
      const classes = [...head.matchAll(/\.([a-z][\w-]*)/gi)].map(([, name]) => name)
      if (around.includes("@layer components") && !head.startsWith("@") && classes.length && !classes.some((name) => SAFELIST.test(name))) dropped.push(head)
      around.push(head)
      start = i + 1
    }
    assert.equal(around.length, 0)
    assert.deepEqual(outside, [])
    assert.deepEqual(broad, [], "Give children under :has() a class to avoid page-wide restyles")
    // Those three are for the pages of an app, which use them by name.
    assert.deepEqual(dropped.filter((head) => !/^\.text-(meta|caption|mono-meta)$/.test(head)), [])
  })
}

test("the order of the layers is Tailwind's, also without Tailwind", () => {
  const css = readFileSync(new URL("../../priv/static/lantern_ui.css", import.meta.url), "utf8")
  assert.match(css, /^@layer theme, ?base, ?components, ?utilities;/)
})

test("what a disabled fieldset locks also looks locked", () => {
  const css = readFileSync(new URL("../../assets/css/lantern_ui.css", import.meta.url), "utf8")
  const [, selector] = css.match(/\n(fieldset:disabled [^{]+) \{\s+opacity/)
  const controls = ["btn", "input-wrap", "segmented-item", "checkbox-row", "radio", "switch"]
  const { document } = new JSDOM(["", "disabled"].map((on) => `<fieldset ${on}>${controls.map((c) => `<i class="lui-${c}"></i>`).join("")}</fieldset>`).join("")).window
  assert.equal(document.querySelectorAll(selector).length, controls.length)
  assert.equal(document.querySelectorAll(`fieldset:not([disabled]) ${selector}`).length, 0)
})
