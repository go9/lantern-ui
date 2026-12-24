import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternTilt } from "../../assets/js/hooks/tilt.js"

let ctx
const value = (name) => ctx.el.style.getPropertyValue(`--lui-tilt-${name}`)
const move = (x, y) => ctx.el.dispatchEvent(new ctx.window.MouseEvent("pointermove", { clientX: x, clientY: y }))

afterEach(() => ctx.unmount())

function mount(still = false) {
  ctx = mountHook({
    mounted() {
      this.el.getBoundingClientRect = () => ({ left: 100, top: 100, width: 200, height: 100 })
      window.matchMedia = () => ({ matches: still })
      Object.setPrototypeOf(this, LanternTilt)
      LanternTilt.mounted.call(this)
    },
  }, `<div class="lui-tilt"><a href="#">Card</a></div>`)
}

test("it leans toward the pointer, and the light is under it", () => {
  mount()
  move(200, 150)
  assert.deepEqual([value("rx"), value("ry"), value("x"), value("y")], ["0deg", "0deg", "50%", "50%"])
  move(300, 100)
  assert.deepEqual([value("rx"), value("ry"), value("x"), value("y")], ["7deg", "7deg", "100%", "0%"])
  assert.equal(ctx.el.hasAttribute("data-lit"), true)
})

test("it goes back when the pointer leaves", () => {
  mount()
  move(300, 100)
  ctx.el.dispatchEvent(new ctx.window.MouseEvent("pointerleave"))
  assert.deepEqual([value("rx"), value("ry"), ctx.el.hasAttribute("data-lit")], ["", "", false])
})

test("with less motion, or without a pointer that hovers, it stands still", () => {
  mount(true)
  move(300, 100)
  assert.deepEqual([value("ry"), ctx.el.hasAttribute("data-lit")], ["", false])
})

test("a patch from the server keeps the lean while the pointer rests on it, and not after", () => {
  mount()
  const patch = () => { ctx.el.removeAttribute("style"); ctx.el.removeAttribute("data-lit"); ctx.hook.updated() }
  move(300, 100)
  patch()
  assert.deepEqual([value("rx"), value("ry"), value("x"), value("y"), ctx.el.hasAttribute("data-lit")], ["7deg", "7deg", "100%", "0%", true])
  ctx.el.dispatchEvent(new ctx.window.MouseEvent("pointerleave"))
  patch()
  assert.deepEqual([value("rx"), ctx.el.hasAttribute("data-lit")], ["", false])
})
