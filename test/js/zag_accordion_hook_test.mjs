// Behavioural tests for the Zag-driven accordion (`assets/js/zag/accordion.js`).
//
// Fixtures mirror the `accordion` HEEx output: `data-zag` root (which IS
// the Zag root), stable item ids, Zag anatomy, `lui-*` styling untouched.

import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { readFile } from "node:fs/promises"
import { mountZag, sleep } from "./helpers/zag_mount.mjs"

const { LanternZagAccordion } = await import("../../assets/js/zag/accordion.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).forEach((m) => m.unmount())
})

test("the stylesheet disables accordion transitions for reduced motion", async () => {
  const css = await readFile(new URL("../../priv/static/lantern_ui.css", import.meta.url), "utf8")
  assert.match(css, /@media \(prefers-reduced-motion: reduce\)/)
  assert.match(css, /\.lui-accordion-trigger,\s*\.lui-accordion-icon \{ transition: none; \}/)
})

function item(id, label, body, open = false) {
  return `
      <div id="${id}" class="lui-accordion-item" data-scope="accordion" data-part="item"
        data-value="${id}"${open ? " data-expanded" : ""}>
        <div class="lui-accordion-header" role="heading" aria-level="3">
          <button type="button" id="${id}-trigger" class="lui-accordion-trigger"
            data-scope="accordion" data-part="item-trigger"
            aria-expanded="${open}" aria-controls="${id}-panel">${label}</button>
        </div>
        <div id="${id}-panel" class="lui-accordion-panel" data-scope="accordion" data-part="item-content"
          role="region" aria-labelledby="${id}-trigger"${open ? "" : " hidden"}>${body}</div>
      </div>`
}

function fixture({ id = "faq", value = null, multiple = false, preventAllClosed = false, extraRoot = "", items = null } = {}) {
  const binding = value ? `data-value='${JSON.stringify(value)}'` : ``
  const list =
    items ??
    item("ship", "Shipping", "Worldwide.", true) + item("ret", "Returns", "Thirty days.", false)
  return `
  <div id="${id}" data-zag ${binding}
    data-scope="accordion" data-part="root"
    data-multiple="${multiple}" data-prevent-all-closed="${preventAllClosed}" ${extraRoot}>
    ${list}
  </div>`
}

function mount(html, opts = {}) {
  const ctx = mountZag(LanternZagAccordion, html, {
    rootId: "faq",
    componentKey: "__lanternAccordion",
    clientEvent: "accordion-toggled",
    ...opts,
  })
  mounts.push(ctx)
  return ctx
}

const panel = (el, id) => el.querySelector(`#${id}-panel`)

test("expanded flags are the initial value; clicking toggles", async () => {
  const { el, component } = mount(fixture())
  await sleep()

  assert.deepEqual(component().api.value.map(String), ["ship"])
  assert.equal(panel(el, "ship").hidden, false)

  el.querySelector("#ret-trigger").focus()
  el.querySelector("#ret-trigger").click()
  await sleep()

  // Single mode: opening returns closes shipping.
  assert.deepEqual(component().api.value.map(String), ["ret"])
  assert.equal(panel(el, "ret").hidden, false)
  assert.equal(panel(el, "ship").hidden, true)
  // Trigger expanded state follows the panels (#3448 audit).
  assert.equal(el.querySelector("#ret-trigger").getAttribute("aria-expanded"), "true")
  assert.equal(el.querySelector("#ship-trigger").getAttribute("aria-expanded"), "false")
})

test("toggle pushes a server event and dispatches a client event", async () => {
  const { el, pushEvent, clientEvents } = mount(
    fixture({ extraRoot: `data-on-change="faq_changed" data-on-change-client="accordion-toggled"` })
  )
  await sleep()

  el.querySelector("#ret-trigger").focus()
  el.querySelector("#ret-trigger").click()
  await sleep()

  assert.deepEqual(pushEvent, [{ event: "faq_changed", payload: { id: "faq", value: ["ret"] } }])
  assert.equal(clientEvents.length, 1)
  assert.deepEqual(clientEvents[0].detail, { id: "faq", value: ["ret"] })
})

test("an unrelated server patch does not reset open state", async () => {
  const ctx = mount(fixture())
  const { el, component } = ctx
  await sleep()

  el.querySelector("#ret-trigger").focus()
  el.querySelector("#ret-trigger").click()
  await sleep()
  assert.deepEqual(component().api.value.map(String), ["ret"])

  ctx.patch((root) => root.setAttribute("class", "wide"))
  await sleep()

  assert.deepEqual(component().api.value.map(String), ["ret"])
  assert.equal(panel(el, "ret").hidden, false)
})

test("ArrowUp/ArrowDown/Home/End move focus; Enter/Space activate", async () => {
  const { el, component, window, document } = mount(
    fixture({
      items:
        item("a", "A", "a.", false) + item("b", "B", "b.", false) + item("c", "C", "c.", false),
    })
  )
  await sleep()

  const triggers = ["a", "b", "c"].map((id) => el.querySelector(`#${id}-trigger`))
  const key = (target, k) =>
    target.dispatchEvent(new window.KeyboardEvent("keydown", { key: k, bubbles: true }))

  triggers[0].focus()
  key(triggers[0], "ArrowDown")
  await sleep()
  assert.equal(document.activeElement, triggers[1])

  key(triggers[1], "ArrowDown")
  await sleep()
  assert.equal(document.activeElement, triggers[2])

  // Wrap around the ends.
  key(triggers[2], "ArrowDown")
  await sleep()
  assert.equal(document.activeElement, triggers[0])

  key(triggers[0], "Home")
  await sleep()
  assert.equal(document.activeElement, triggers[0])

  key(triggers[0], "End")
  await sleep()
  assert.equal(document.activeElement, triggers[2])

  // Enter activates the focused header (native button activation).
  triggers[2].focus()
  key(triggers[2], "Enter")
  await sleep()
  triggers[2].click()
  await sleep()
  assert.deepEqual(component().api.value.map(String), ["c"])
})

test("prevent_all_closed keeps the last open item expanded and inoperable", async () => {
  const { el, component } = mount(
    fixture({
      multiple: true,
      preventAllClosed: true,
      items: item("a", "A", "a.", true) + item("b", "B", "b.", false),
    })
  )
  await sleep()

  // The lone open trigger is marked inoperable...
  assert.equal(el.querySelector("#a-trigger").getAttribute("aria-disabled"), "true")

  // ...and cannot be closed.
  el.querySelector("#a-trigger").focus()
  el.querySelector("#a-trigger").click()
  await sleep()
  assert.deepEqual(component().api.value.map(String), ["a"])

  // Opening another frees it.
  el.querySelector("#b-trigger").focus()
  el.querySelector("#b-trigger").click()
  await sleep()
  assert.deepEqual(component().api.value.map(String).sort(), ["a", "b"])
  assert.equal(el.querySelector("#a-trigger").hasAttribute("aria-disabled"), false)
})

test("multiple mode keeps several items open", async () => {  const { el, component } = mount(
    fixture({
      multiple: true,
      items: item("a", "A", "a.", true) + item("b", "B", "b.", false),
    })
  )
  await sleep()

  el.querySelector("#b-trigger").focus()
  el.querySelector("#b-trigger").click()
  await sleep()

  assert.deepEqual(component().api.value.map(String).sort(), ["a", "b"])
})

const values = (ctx) => ctx.component().api.value.map(String)

const toggle = async (ctx, id) => {
  const trigger = ctx.el.querySelector(`#${id}-trigger`)
  trigger.focus()
  trigger.click()
  await sleep()
}

test("value alone does not stop people from opening and closing", async () => {
  const ctx = mount(fixture({ value: ["ship"] }))
  await sleep()
  assert.deepEqual(values(ctx), ["ship"])

  await toggle(ctx, "ret")
  assert.deepEqual(values(ctx), ["ret"])
  ctx.patch((root) => root.setAttribute("class", "wide"))
  assert.deepEqual(values(ctx), ["ret"], "the same value again is not a change")
})

test("a new value wins over what a person opened, and is not reported back", async () => {
  const ctx = mount(fixture({ value: ["ship"], extraRoot: `data-on-change="faq_changed"` }))
  await sleep()

  ctx.patch((root) => root.setAttribute("data-value", '["ret"]'))
  await sleep()
  assert.deepEqual(values(ctx), ["ret"])
  assert.equal(panel(ctx.el, "ret").hidden, false)
  assert.deepEqual(ctx.pushEvent, [])

  // The next click is a person's, also when it goes back to what the server said.
  await toggle(ctx, "ship")
  await toggle(ctx, "ret")
  assert.deepEqual(ctx.pushEvent.map(({ payload }) => payload.value), [["ship"], ["ret"]])
})

test("a changed `expanded` wins for that item and leaves the others", async () => {
  const items = ["a", "b", "c"].map((id) => item(id, id, id, id === "a")).join("")
  const ctx = mount(fixture({ multiple: true, items }))
  await sleep()
  await toggle(ctx, "b")

  ctx.patch((root) => root.querySelector("#c").toggleAttribute("data-expanded", true))
  await sleep()
  assert.deepEqual(values(ctx).sort(), ["a", "b", "c"])

  ctx.patch((root) => root.querySelector("#a").removeAttribute("data-expanded"))
  await sleep()
  assert.deepEqual(values(ctx).sort(), ["b", "c"])
})

test("one at a time: the item the server opens closes the other", async () => {
  const ctx = mount(fixture())
  await sleep()
  ctx.patch((root) => root.querySelector("#ret").toggleAttribute("data-expanded", true))
  await sleep()
  assert.deepEqual(values(ctx), ["ret"])
})

test("nested accordions stay isolated", async () => {
  const { el, component } = mount(
    fixture({
      items:
        item("outer", "Outer", "outer.", true).replace(
          "outer.",
          `outer.<div id="inner" data-zag data-scope="accordion" data-part="root" data-multiple="false" data-prevent-all-closed="false">${item(
            "in1",
            "Inner",
            "inner.",
            false
          )}</div>`
        ),
    })
  )
  await sleep()

  // Mount the inner machine against the LIVE inner root (same document).
  const innerHook = Object.create(LanternZagAccordion)
  Object.assign(innerHook, {
    el: el.querySelector("#inner"),
    pushEvent() {},
    handleEvent() {},
  })
  innerHook.mounted()
  mounts.push({ unmount: () => innerHook.destroyed?.() })
  await sleep()

  innerHook.el.querySelector("#in1-trigger").focus()
  innerHook.el.querySelector("#in1-trigger").click()
  await sleep()

  assert.deepEqual(innerHook.el.__lanternAccordion.api.value.map(String), ["in1"])
  // The outer machine never adopted the inner item.
  assert.deepEqual(component().api.value.map(String), ["outer"])
  assert.equal(panel(el, "outer").hidden, false)
})
