// Behavioural tests for the Zag-driven tabs (`assets/js/zag/tabs.js`),
// serving hooked `tabs_list/1` (segmented + underline).
//
// Fixtures mirror the `tabs_list` HEEx output: `data-zag` root (which IS
// the Zag root + list), Zag trigger anatomy, `lui-*` styling untouched.
// Patch/navigate/URL stay the source of truth — the machine never
// intercepts activation; keyboard uses the manual model (arrows move
// focus, Enter activates natively).

import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { hooks, mountHook } from "./helpers/dom.mjs"
import { mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"

const { LanternZagTabs } = await import("../../assets/js/zag/tabs.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).forEach((m) => m.unmount())
})

function tab(name, label, { link = false, active = false } = {}) {
  const base = `class="lui-tab${active ? " lui-tab-active" : ""}" data-scope="tabs" data-part="trigger" data-value="${name}" role="tab" aria-selected="${active}" tabindex="${active ? "0" : "-1"}"`
  if (link) return `<a href="/tickets?scope=${name}" ${base}>${label}</a>`
  return `<button type="button" ${base}>${label}</button>`
}

function fixture({ id = "scope", activeTab = "all", extraRoot = "" } = {}) {
  const activeAttr = activeTab === null ? "" : `data-active-tab="${activeTab}"`
  return `
  <div id="${id}" data-zag ${activeAttr}
    data-scope="tabs" data-variant="segmented" data-size="sm" role="tablist" ${extraRoot}>
    ${tab("all", "All", { active: activeTab === "all" })}
    ${tab("active", "Active", { active: activeTab === "active" })}
    ${tab("backlog", "Backlog", { active: activeTab === "backlog" })}
  </div>`
}

function linkFixture({ id = "orders", activeTab = "pending" } = {}) {
  return `
  <div id="${id}" data-zag data-active-tab="${activeTab}"
    data-scope="tabs" data-variant="underline" role="tablist">
    ${tab("all", "All", { link: true, active: false })}
    ${tab("pending", "Pending", { link: true, active: true })}
  </div>`
}

function mount(html, rootId, opts = {}) {
  const ctx = mountZag(LanternZagTabs, html, {
    rootId,
    componentKey: "__lanternTabs",
    clientEvent: "tab-picked",
    ...opts,
  })
  mounts.push(ctx)
  return ctx
}

test("controlled (active_tab): machine follows the server value; arrows move focus without activating", async () => {
  const { el, component, window, document } = mount(fixture(), "scope")
  await sleep()

  assert.equal(component().api.value, "all")

  const triggers = [...el.querySelectorAll('[data-part="trigger"]')]
  triggers[0].focus()
  triggers[0].dispatchEvent(new window.KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true }))
  await waitFor(() => document.activeElement === triggers[1])

  // Manual model: focus moved, value unchanged (no auto-activation).
  assert.equal(document.activeElement, triggers[1])
  assert.equal(component().api.value, "all")
})

test("controlled: a server active_tab patch re-points the machine", async () => {
  const ctx = mount(fixture({ activeTab: "all" }), "scope")
  const { el, component } = ctx
  await sleep()

  ctx.patch((root) => root.setAttribute("data-active-tab", "backlog"))
  await sleep()

  assert.equal(component().api.value, "backlog")
  void el
})

test("controlled: an unrelated patch does not reset client highlight", async () => {
  const ctx = mount(fixture({ activeTab: "all" }), "scope")
  const { el, component, window } = ctx
  await sleep()

  const triggers = [...el.querySelectorAll('[data-part="trigger"]')]
  triggers[0].focus()
  triggers[0].dispatchEvent(new window.KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true }))
  await sleep()

  ctx.patch((root) => root.setAttribute("data-size", "md"))
  await sleep()

  // No active_tab change: the machine keeps client state.
  assert.equal(component().api.value, "all")
})

test("link tabs keep navigating: machine never preventDefaults activation", async () => {
  const { el, component } = mount(linkFixture(), "orders")
  await sleep()

  const pending = el.querySelector('[data-value="pending"]')
  assert.equal(pending.tagName, "A")

  const clicked = []
  pending.addEventListener("click", (e) => clicked.push(e.defaultPrevented))
  pending.click()
  await sleep()

  assert.deepEqual(clicked, [false])
  assert.equal(component().api.value, "pending")
})

test("selection pushes a server event and dispatches a client event", async () => {
  const { el, pushEvent, clientEvents, component, patch } = mount(
    fixture({ extraRoot: `data-on-change="scope_changed" data-on-change-client="tab-picked"` }),
    "scope"
  )
  await sleep()

  // Button tabs have no native navigation; select through the machine.
  el.__lanternTabs.api.setValue("active")
  await sleep()

  assert.deepEqual(pushEvent, [{ event: "scope_changed", payload: { id: "scope", value: "active" } }])
  assert.equal(clientEvents.length, 1)
  assert.deepEqual(clientEvents[0].detail, { id: "scope", value: "active" })

  // Tabs are server-driven (`data-active-tab`): the machine holds until the
  // server patch flows in — then selection state is DOM truth, not just
  // machine state (#3448 audit).
  patch((root) => root.setAttribute("data-active-tab", "active"))
  await waitFor(() => component().api.value === "active")
  const trigger = (name) => el.querySelector(`[data-part="trigger"][data-value="${name}"]`)
  assert.equal(trigger("active").getAttribute("aria-selected"), "true")
  assert.equal(trigger("active").getAttribute("tabindex"), "0")
  assert.equal(trigger("all").getAttribute("aria-selected"), "false")
  assert.equal(trigger("all").getAttribute("tabindex"), "-1")
})

test("server set-value drives the machine with id scoping", async () => {
  const { component, serverPush } = mount(fixture(), "scope")
  await sleep()

  serverPush("lantern:tabs:set-value", { id: "nope", value: "backlog" })
  await sleep(30)
  assert.equal(component().api.value, "all")

  serverPush("lantern:tabs:set-value", { id: "scope", value: "backlog" })
  await sleep()
  assert.equal(component().api.value, "backlog")
})

test("panels on the page: the browser switches them, also with the arrows", async () => {
  const html = `<div class="lui-tabs"><div id="i-list" role="tablist" data-zag data-scope="tabs" data-default-value="0">
    ${["0", "1"].map((i) => `<button id="tabs:i-list:trigger-${i}" class="lui-tab" data-scope="tabs" data-part="trigger" data-value="${i}" role="tab">${i}</button>`).join("")}</div>
    ${["0", "1"].map((i) => `<div id="tabs:i-list:content-${i}" data-scope="tabs" data-part="content" data-value="${i}" role="tabpanel" ${i > 0 ? "hidden" : ""}></div>`).join("")}</div>`
  const { el, document } = mount(html, "i-list")
  const panels = [...document.querySelectorAll("[role=tabpanel]")]
  const tabs = [...el.querySelectorAll("[role=tab]")]
  assert.deepEqual(panels.map((p) => p.hidden), [false, true])
  tabs[1].click()
  await waitFor(() => panels[0].hidden)
  assert.equal(panels[1].hidden, false)
  assert.ok(tabs[1].classList.contains("lui-tab-active"))
  assert.ok(!tabs[0].classList.contains("lui-tab-active"))
  assert.equal(tabs[1].getAttribute("aria-controls"), panels[1].id)
})

const stops = (el) =>
  [...el.querySelectorAll('[data-part="trigger"]')].map((t) => t.getAttribute("tabindex"))

test("keyboard: Home, End and arrows skip disabled tabs; the list is one tab stop", async () => {
  const { el, window, document } = mount(
    `<div id="keys" data-zag data-active-tab="a" data-scope="tabs" role="tablist">
      ${tab("a", "A", { active: true })}
      ${tab("b", "B").replace("data-value", "data-disabled-item disabled data-value")}
      ${tab("c", "C")}
    </div>`,
    "keys"
  )
  await sleep()

  const [a, , c] = el.querySelectorAll('[data-part="trigger"]')
  assert.deepEqual(stops(el), ["0", "-1", "-1"])

  const press = async (key, expected) => {
    document.activeElement.dispatchEvent(new window.KeyboardEvent("keydown", { key, bubbles: true }))
    await waitFor(() => document.activeElement === expected)
  }
  a.focus()
  await press("ArrowRight", c)
  await press("ArrowRight", a)
  await press("End", c)
  await press("Home", a)
})

test("the open panel is tied to its tab and no tab points at a missing panel", async () => {
  const ctx = mount(
    `<div class="lui-tabs">
      <div id="p" data-zag data-active-tab="a" data-scope="tabs" role="tablist">
        ${tab("a", "A", { active: true })}${tab("b", "B")}
      </div>
      <div data-scope="tabs" data-part="content" data-value="a" role="tabpanel">first</div>
    </div>`,
    "p"
  )
  await sleep()

  const { el, document } = ctx
  const [a, b] = el.querySelectorAll('[data-part="trigger"]')
  const panel = document.querySelector('[role="tabpanel"]')
  assert.equal(a.getAttribute("aria-controls"), panel.id)
  assert.equal(panel.getAttribute("aria-labelledby"), a.id)
  assert.equal(b.hasAttribute("aria-controls"), false)
})

test("a patch that moves active_tab never clicks a link tab", async () => {
  const ctx = mount(linkFixture(), "orders")
  await sleep()

  let clicks = 0
  // Zag's synthetic click does not bubble: listen on the way down.
  const count = (e) => {
    clicks += 1
    e.preventDefault()
  }
  ctx.el.addEventListener("click", count, true)
  ctx.patch((root) => root.setAttribute("data-active-tab", "all"))
  await sleep(50)

  assert.equal(clicks, 0)
})

test("the open tab is in sight in a row that scrolls", async () => {
  const lay = (el, scrolled = 0) => {
    Object.defineProperties(el, { clientWidth: { value: 100 }, scrollWidth: { value: 300 } })
    el.getBoundingClientRect = () => ({ left: 0, right: 100, width: 100 })
    ;[...el.children].forEach((tab, i) => {
      tab.getBoundingClientRect = () => ({ left: i * 100 - el.scrollLeft, right: i * 100 + 100 - el.scrollLeft, width: 100 })
    })
    el.scrollLeft = scrolled
  }
  const ctx = mount(fixture({ activeTab: "all" }), "scope")
  await sleep()
  lay(ctx.el)
  ctx.patch((root) => root.setAttribute("data-active-tab", "backlog"))
  await sleep()
  assert.equal(ctx.el.scrollLeft, 200)
  // A patch that opens no other tab leaves the row where people put it.
  ctx.el.scrollLeft = 0
  ctx.patch(() => {})
  await sleep()
  assert.equal(ctx.el.scrollLeft, 0)
})

test("LanternTabs scrolls a radio group to the open tab, once", () => {
  const { el, hook, unmount } = mountHook(
    hooks.LanternTabs,
    `<div id="t" role="radiogroup" data-active-tab="a"><a data-part="segment" data-value="a"></a><a data-part="segment" data-value="b"></a></div>`,
    { rootId: "t" },
  )
  Object.defineProperties(el, { clientWidth: { value: 200 }, scrollWidth: { value: 400 } })
  el.getBoundingClientRect = () => ({ left: 0, right: 200, width: 200 })
  el.lastElementChild.getBoundingClientRect = () => ({ left: 200, right: 400, width: 200 })
  el.dataset.activeTab = "b"
  hook.updated()
  assert.equal(el.scrollLeft, 200)
  el.scrollLeft = 0
  hook.updated()
  assert.equal(el.scrollLeft, 0)
  unmount()
})
