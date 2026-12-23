import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks, mountHook, press } from "./helpers/dom.mjs"

test("the dash comes from the server, and Space works as on any checkbox", () => {
  const ctx = mountHook(hooks.LanternCheckbox, `<input type="checkbox" data-indeterminate>`)
  assert.equal(ctx.el.indeterminate, true)
  press(ctx.el, " ")
  assert.deepEqual([ctx.el.checked, ctx.el.indeterminate], [true, false])
  ctx.hook.updated()
  assert.equal(ctx.el.indeterminate, true)
  ctx.el.removeAttribute("data-indeterminate")
  ctx.hook.updated()
  assert.deepEqual([ctx.el.checked, ctx.el.indeterminate], [true, false])
  ctx.unmount()
})
