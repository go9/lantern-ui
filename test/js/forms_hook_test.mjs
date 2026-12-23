// What Lantern adds to the browser's own controls. That they keep, post and reset like plain fields
// in LiveView is in test/qa/forms.mjs.
import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { LanternSlider } from "../../assets/js/hooks/forms.js"
import { installBehaviours } from "../../assets/js/behaviours.js"
import { mountHook, sleep } from "./helpers/dom.mjs"

let mounted
afterEach(() => mounted.unmount())
const $ = (selector) => mounted.document.querySelector(selector)
const input = (el, value) => {
  el.value = value
  el.dispatchEvent(new Event("input", { bubbles: true }))
}

test("LanternSlider: the number and the fill follow the thumb, a patch and a reset", async () => {
  mounted = mountHook(LanternSlider, `<form><div class="lui-field"><span class="lui-slider-value"></span>
    <input type="range" id="c" min="0" max="200" value="30" data-value-text="{value}%"></div></form>`, { rootId: "c" })
  const shows = (value, fill) => {
    assert.equal($(".lui-slider-value").textContent, `${value}%`)
    assert.equal(mounted.el.getAttribute("aria-valuetext"), `${value}%`)
    assert.equal(mounted.el.style.getPropertyValue("--lui-slider-pct"), fill)
  }
  shows(30, "15%")
  input(mounted.el, "50")
  shows(50, "25%")
  mounted.el.value = "100"
  mounted.hook.updated()
  shows(100, "50%")
  $("form").reset()
  await sleep(5)
  shows(30, "15%")
})

test("color_input: the text and the picker follow each other, and the form hears one name", () => {
  mounted = mountHook({ mounted() {} }, `<form><input type="color" class="lui-color-swatch"><input
    type="text" class="lui-color-hex" name="color"></form>`)
  installBehaviours(mounted.document)
  const [swatch, text] = $("form").elements
  const heard = []
  mounted.window.addEventListener("input", ({ target }) => heard.push(target.name)) // where LiveView listens
  input(swatch, "#ff8800")
  assert.equal(text.value, "#ff8800")
  assert.deepEqual(heard, ["color"])

  input(text, "#0f0")
  assert.equal(swatch.value, "#00ff00")
  input(text, "")
  assert.equal(swatch.value, "#000000")
})
