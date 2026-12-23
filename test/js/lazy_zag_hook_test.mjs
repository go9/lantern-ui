import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks } from "./helpers/dom.mjs"
import { mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"

const LAZY_HOOKS = [
  "LanternOverlay", "LanternSlider", "LanternSelect", "LanternModal", "LanternSheet",
  "LanternDropdown", "LanternMenu", "LanternTooltip", "LanternSwitch", "LanternRadio",
  "LanternAccordion", "LanternTabs", "LanternPagination", "LanternField", "LanternMoney", "LanternColor",
]
const CALLBACKS = ["beforeUpdate", "updated", "disconnected", "reconnected", "destroyed"]

const root = { hasAttribute: (name) => name === "data-zag" }

for (const name of LAZY_HOOKS) {
  test(`${name} forwards every lifecycle callback to the hook it loads`, () => {
    const seen = []
    const ctx = Object.create(hooks.Hooks[name])
    ctx.el = root
    ctx._zagDelegate = Object.fromEntries(CALLBACKS.map((cb) => [cb, () => seen.push(cb)]))
    for (const cb of CALLBACKS) ctx[cb]?.()
    assert.deepEqual(seen, CALLBACKS)
  })
}

test("a hook destroyed while its chunk is loading never starts a machine", async () => {
  const ctx = mountZag(hooks.LanternSheet, `
    <div id="s" data-zag data-default-value="false" data-close-on-esc="true" hidden>
      <div data-scope="dialog" data-part="content" role="dialog" aria-modal="true"></div>
    </div>`, { rootId: "s" })
  // A live navigation destroys the old view's hooks before its DOM is swapped.
  ctx.hook.destroyed()
  await sleep(200)
  assert.equal(ctx.el.__lanternSheet, undefined)
  ctx.unmount()
})

test("a patch that lands while the chunk is loading is not lost", async () => {
  const ctx = mountZag(hooks.LanternSheet, `
    <div id="s" data-zag data-default-value="false" hidden>
      <div data-scope="dialog" data-part="content" role="dialog"></div>
    </div>`, { rootId: "s", componentKey: "__lanternSheet" })
  ctx.patch((el) => {
    el.dataset.open = ""
    el.hidden = false
  })
  assert.equal(ctx.component(), undefined)
  await waitFor(() => ctx.component()?.api.open)
  ctx.unmount()
})
