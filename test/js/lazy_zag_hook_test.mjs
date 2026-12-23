import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks, mountHook } from "./helpers/dom.mjs"
import { mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"
import { lazyHook, send } from "../../assets/js/lazy.js"

const LAZY_HOOKS = [
  "LanternOverlay", "LanternSlider", "LanternSelect", "LanternModal", "LanternSheet",
  "LanternDropdown", "LanternTooltip", "LanternAccordion", "LanternTabs", "LanternMoney",
  "ChartInteraction", "LanternCalendar", "LanternDatetimeField", "LanternPicker",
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
    <div id="s" data-zag data-close-on-esc="true" hidden>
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
    <div id="s" data-zag hidden>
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

test("a calendar loads with its first page and can reach its component", async () => {
  const m = mountHook(hooks.LanternCalendar, `<div data-value="2026-12-24" data-on-change="pick" phx-target="3"></div>`)
  await waitFor(() => m.el.querySelector("[data-date]"))
  m.hook.updated() // it has no `beforeUpdate`, so that must be no error either
  m.hook.beforeUpdate()
  m.el.querySelector('[data-date="2026-12-25"]').click()
  assert.deepEqual(m.pushEventTo.map(({ target, event }) => [target, event]), [["3", "pick"]])
  m.unmount()
})

test("a picker loads with what it needs to float", async () => {
  const m = mountHook(
    hooks.LanternPicker,
    `<div><div class="lui-dtf"><input value="2026-12-24"><button data-part="toggle"></button></div>` +
      `<div id="c" data-part="panel" hidden></div></div>`
  )
  const toggle = m.el.querySelector("button")
  await waitFor(() => toggle.hasAttribute("aria-expanded"))
  for (const name of ["getComputedStyle", "Element", "HTMLElement", "Node", "ResizeObserver"]) globalThis[name] = m.window[name]
  toggle.click()
  assert.equal(m.document.getElementById("c").hidden, false)
  toggle.click()
  await sleep(20)
  m.unmount()
})

// Attributes a hook writes must survive patches, which takes `this.js()`.
test("the Zag delegate keeps the hook's js() API", async () => {
  const ctx = mountZag(hooks.LanternTabs, `
    <div class="lui-tabs">
      <div id="t" data-zag data-active-tab="a" data-scope="tabs" role="tablist">
        <button type="button" data-scope="tabs" data-part="trigger" data-value="a" role="tab">A</button>
      </div>
      <div data-scope="tabs" data-part="content" data-value="a" role="tabpanel">first</div>
    </div>`, { rootId: "t", componentKey: "__lanternTabs" })
  const sticky = []
  ctx.hook.js = () => ({
    setAttribute: (node, name, value) => {
      sticky.push(name)
      node.setAttribute(name, value)
    },
  })
  await waitFor(() => sticky.includes("aria-labelledby"))
  assert.ok(sticky.includes("id"))
  ctx.unmount()
})

test("a hook that loads later sends to the component in phx-target", async () => {
  const sent = []
  const hook = {
    ...lazyHook(async () => ({ mounted() { this.pushEvent("open", { id: "p" }) } })),
    el: { isConnected: true, getAttribute: (name) => (name === "phx-target" ? "3" : null) },
    pushEvent: () => assert.fail("went to the page"),
    pushEventTo: (...args) => void sent.push(args.slice(0, 3)),
    handleEvent() {},
  }
  hook.mounted()
  await sleep()
  assert.deepEqual(sent, [["3", "open", { id: "p" }]])
})

test("the answer of a component is the one that pushEvent gives", async () => {
  const hook = (result) => ({ el: { getAttribute: () => "3" }, pushEventTo: async () => [result] })
  assert.deepEqual(await send(hook({ status: "fulfilled", value: { reply: { ok: 1 }, ref: 1 } }), "e", {}), { ok: 1 })
  await assert.rejects(send(hook({ status: "rejected", reason: new Error("gone") }), "e", {}), /gone/)
})
