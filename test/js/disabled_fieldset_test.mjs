import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import test from "node:test"
import { JSDOM } from "jsdom"

test("what a disabled fieldset locks also looks locked", () => {
  const css = readFileSync(new URL("../../assets/css/lantern_ui.css", import.meta.url), "utf8")
  const [, selector] = css.match(/\n(fieldset:disabled [^{]+) \{\s+opacity/)
  const controls = ["btn", "input-wrap", "segmented-item", "checkbox-row", "radio", "switch"]
  const { document } = new JSDOM(["", "disabled"].map((on) => `<fieldset ${on}>${controls.map((c) => `<i class="lui-${c}"></i>`).join("")}</fieldset>`).join("")).window
  assert.equal(document.querySelectorAll(selector).length, controls.length)
  assert.equal(document.querySelectorAll(`fieldset:not([disabled]) ${selector}`).length, 0)
})
