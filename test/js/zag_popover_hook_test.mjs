// Behavioural tests for the Zag-driven popover (`assets/js/zag/popover.js`).
//
// Fixtures mirror the `popover` HEEx output: `data-zag` root, Zag anatomy
// (`data-scope="popover"` + `data-part`), `role="dialog"` (a surface, never
// a menu), `lui-*` styling untouched.

import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { dismissOutside, mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"

const { LanternZagPopover } = await import("../../assets/js/zag/popover.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).forEach((m) => m.unmount())
})

function fixture({ id = "pop1", mode = "client", open = false, extraRoot = "" } = {}) {
  const binding =
    mode === "controlled"
      ? `data-controlled data-value="${open}"`
      : `data-default-value="${open}"`
  return `
  <div id="${id}" data-zag ${binding}
    data-placement="bottom-start" ${extraRoot}>
    <div id="popover:pop1:trigger" data-scope="popover" data-part="trigger"><button>Filters</button></div>
    <div data-scope="popover" data-part="positioner">
      <div data-scope="popover" data-part="content" class="lui-popover-panel" role="dialog" aria-labelledby="popover:pop1:trigger" hidden>
        <button id="panel-first">First</button>
        <div id="panel-body">Body</div>
        <button id="panel-last">Last</button>
      </div>
    </div>
  </div>`
}

function mount(html, opts = {}) {
  const ctx = mountZag(LanternZagPopover, html, {
    rootId: "pop1",
    componentKey: "__lanternPopover",
    ...opts,
  })
  mounts.push(ctx)
  return ctx
}

const content = (el) => el.querySelector('[data-part="content"]')

test("client mode: clicking the trigger toggles the panel", async () => {
  const { el, component } = mount(fixture())
  await sleep()

  assert.equal(component().api.open, false)
  assert.equal(content(el).hidden, true)

  el.querySelector('[data-part="trigger"] button').click()
  await sleep()
  assert.equal(component().api.open, true)
  assert.equal(content(el).hidden, false)
  assert.equal(content(el).getAttribute("role"), "dialog")

  el.querySelector('[data-part="trigger"] button').click()
  await sleep()
  assert.equal(component().api.open, false)
  await waitFor(() => content(el).hidden === true)
})

test("client mode: clicking inside the panel does not close it (surface, not menu)", async () => {
  const { el, component } = mount(fixture())
  await sleep()

  el.querySelector('[data-part="trigger"] button').click()
  await sleep()
  assert.equal(component().api.open, true)

  el.querySelector("#panel-body").dispatchEvent(
    new el.ownerDocument.defaultView.MouseEvent("click", { bubbles: true })
  )
  await sleep()
  assert.equal(component().api.open, true)
})

test("modal popover keeps Tab focus inside the open panel", async () => {
  const { el, component, document, window } = mount(
    fixture({ extraRoot: 'data-modal="true"' })
  )
  window.HTMLElement.prototype.getClientRects = function getClientRects() {
    return this.closest("[hidden]") ? [] : [{}]
  }
  await sleep()
  el.querySelector('[data-part="trigger"] button').click()
  await waitFor(() => component().api.open === true)

  const first = el.querySelector("#panel-first")
  const last = el.querySelector("#panel-last")
  assert.equal(content(el).getAttribute("aria-modal"), "true")
  await sleep(80)
  last.focus()
  last.dispatchEvent(new window.KeyboardEvent("keydown", {
    key: "Tab",
    bubbles: true,
    cancelable: true,
  }))
  await sleep()

  assert.equal(document.activeElement.id, first.id)
})

test("client mode: outside pointerdown dismisses the panel", async () => {
  const { el, component, document } = mount(fixture())
  await sleep()

  el.querySelector('[data-part="trigger"] button').click()
  await waitFor(() => component().api.open === true)

  await dismissOutside(document, () => component().api.open)
  await waitFor(() => content(el).hidden === true)
})

test("client mode: open change pushes a server event", async () => {
  const { el, pushEvent } = mount(
    fixture({ extraRoot: `data-on-change="pop_changed"` })
  )
  await sleep()

  el.querySelector('[data-part="trigger"] button').click()
  await sleep()

  assert.deepEqual(pushEvent, [{ event: "pop_changed", payload: { id: "pop1", open: true } }])
})

test("client mode: an unrelated server patch does not reset open state", async () => {
  const ctx = mount(fixture())
  const { el, component } = ctx
  await sleep()

  el.querySelector('[data-part="trigger"] button').click()
  await sleep()
  assert.equal(content(el).hidden, false)

  ctx.patch((root) => root.setAttribute("data-placement", "top-start"))
  await sleep()

  assert.equal(component().api.open, true)
  assert.equal(content(el).hidden, false)
})

test("controlled mode: the server value is truth on mount and on patch", async () => {
  const ctx = mount(fixture({ mode: "controlled", open: true }))
  const { el, component } = ctx
  await sleep(50)

  assert.equal(component().api.open, true)

  ctx.patch((root) => root.setAttribute("data-value", "false"))
  await sleep()
  assert.equal(component().api.open, false)
  assert.equal(content(el).hidden, true)
})

test("client close plays the fade+scale exit before hiding", async () => {
  const { el, component } = mount(fixture())
  await sleep()

  el.querySelector('[data-part="trigger"] button').click()
  await waitFor(() => component().api.open === true)

  el.querySelector('[data-part="trigger"] button').click()
  await waitFor(() => component().api.open === false)
  assert.equal(el.getAttribute("data-closing"), "")
  assert.equal(content(el).hidden, false)

  await waitFor(() => content(el).hidden === true, { timeout: 2000 })
  assert.equal(el.hasAttribute("data-closing"), false)
})

test("server and DOM set-open events drive the machine", async () => {
  const { el, component, serverPush } = mount(fixture())
  await sleep()

  serverPush("lantern:popover:set-open", { id: "pop1", open: true })
  await sleep()
  assert.equal(component().api.open, true)

  el.dispatchEvent(
    new el.ownerDocument.defaultView.CustomEvent("lantern:popover:set-open", {
      bubbles: true,
      detail: { open: false },
    })
  )
  await sleep()
  assert.equal(component().api.open, false)

  serverPush("lantern:popover:set-open", { id: "other", open: true })
  await sleep()
  assert.equal(component().api.open, false)
})

test("the button inside has the ARIA, not the element around it, also after a patch", async () => {
  const ctx = mount(fixture())
  const { el, component } = ctx
  const trigger = el.querySelector('[data-part="trigger"]')
  const button = trigger.querySelector("button")
  await sleep()
  assert.equal(button.getAttribute("aria-haspopup"), "dialog")
  assert.equal(button.getAttribute("aria-expanded"), "false")
  assert.equal(button.getAttribute("aria-controls"), content(el).id)

  button.click()
  await waitFor(() => component().api.open === true)
  ctx.patch((root) => root.setAttribute("data-placement", "top-start"))
  await sleep()
  assert.equal(button.getAttribute("aria-expanded"), "true")
  for (const name of ["aria-haspopup", "aria-expanded", "aria-controls"])
    assert.equal(trigger.hasAttribute(name), false, name)
  assert.equal(content(el).getAttribute("aria-labelledby"), trigger.id)
})

test("Escape gives the focus back to the button", async () => {
  const { el, component, document, window } = mount(fixture())
  const button = el.querySelector('[data-part="trigger"] button')
  await sleep()
  button.focus()
  button.click()
  await waitFor(() => component().api.open === true)
  await sleep(60)
  document.dispatchEvent(new window.KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }))
  await waitFor(() => component().api.open === false)
  await waitFor(() => document.activeElement === button)
})

test("the button does not submit the form around it, also after a patch", async () => {
  const ctx = mount(fixture())
  const button = ctx.el.querySelector("button")
  await sleep()
  assert.equal(button.type, "button")
  ctx.patch(() => button.removeAttribute("type"))
  assert.equal(button.type, "button")
})
