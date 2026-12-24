// Behavioural tests for the Zag-driven tooltip (`assets/js/zag/tooltip.js`).
//
// Fixtures mirror the `tooltip` HEEx output: `data-zag` root, Zag anatomy
// (`data-scope="tooltip"` + `data-part`), `lui-*` styling untouched.

import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"

const { LanternZagTooltip } = await import("../../assets/js/zag/tooltip.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).forEach((m) => m.unmount())
})

function fixture() {
  return `
  <span id="tip1" data-zag data-placement="top" data-delay="0">
    <span data-scope="tooltip" data-part="trigger"><button>Hover me</button></span>
    <span data-scope="tooltip" data-part="positioner">
      <span data-scope="tooltip" data-part="content" class="lui-tooltip" role="tooltip" hidden>Tip text</span>
    </span>
  </span>`
}

function mount(html, opts = {}) {
  const ctx = mountZag(LanternZagTooltip, html, {
    rootId: "tip1",
    componentKey: "__lanternTooltip",
    ...opts,
  })
  mounts.push(ctx)
  return ctx
}

const content = (el) => el.querySelector('[data-part="content"]')
// Zag opens on pointermove/pointerover (never pointerenter) and closes on
// pointerleave — see tooltip.connect.mjs.
const openTooltip = (el) => {
  el.querySelector('[data-part="trigger"]').dispatchEvent(
    new el.ownerDocument.defaultView.Event("pointerover", { bubbles: true })
  )
}
const closeTooltip = (el) => {
  el.querySelector('[data-part="trigger"]').dispatchEvent(
    new el.ownerDocument.defaultView.Event("pointerleave", { bubbles: true })
  )
}

test("hover opens the tip, leaving closes it", async () => {
  const { el, component } = mount(fixture())
  await sleep()

  assert.equal(component().api.open, false)
  assert.equal(content(el).hidden, true)

  openTooltip(el)
  await waitFor(() => component().api.open === true)
  assert.equal(content(el).hidden, false)

  closeTooltip(el)
  await waitFor(() => component().api.open === false)
  assert.equal(content(el).hidden, true)
})

test("an unrelated server patch does not reset open state", async () => {
  const ctx = mount(fixture())
  const { el, component } = ctx
  await sleep()

  openTooltip(el)
  await waitFor(() => component().api.open === true)
  assert.equal(content(el).hidden, false)

  // A patch that re-renders chrome (delay) while open: the machine wins.
  ctx.patch((root) => root.setAttribute("data-delay", "500"))
  await sleep()

  assert.equal(component().api.open, true)
  assert.equal(content(el).hidden, false)
})

const OTHERS = {
  text: "Hover me",
  "a disabled button": '<button disabled aria-label="Copy">x</button>',
  "a disabled link": '<a role="link" aria-disabled="true">x</a>',
}

test("the control inside is the only tab stop and has the description", async () => {
  const ctx = mount(fixture().replace("<button>", '<button aria-describedby="help">'))
  await sleep()
  const trigger = ctx.el.querySelector('[data-part="trigger"]')
  const button = ctx.el.querySelector("button")
  // A second render must not add the id again.
  ctx.patch((root) => root.setAttribute("data-delay", "10"))
  await sleep()
  assert.equal(trigger.hasAttribute("tabindex"), false)
  assert.equal(trigger.hasAttribute("aria-describedby"), false)
  assert.equal(button.getAttribute("aria-describedby"), `help ${content(ctx.el).id}`)
})

for (const [name, inner] of Object.entries(OTHERS)) {
  test(`around ${name} the tooltip itself is the tab stop`, async () => {
    const { el } = mount(fixture().replace("<button>Hover me</button>", inner))
    await sleep()
    const trigger = el.querySelector('[data-part="trigger"]')
    assert.equal(trigger.getAttribute("tabindex"), "0")
    assert.equal(trigger.getAttribute("aria-describedby"), content(el).id)
  })
}

test("the tab stop moves when a patch disables or enables the button", async () => {
  const ctx = mount(fixture())
  await sleep()
  const trigger = ctx.el.querySelector('[data-part="trigger"]')
  const button = ctx.el.querySelector("button")
  ctx.patch(() => (button.disabled = true))
  await sleep()
  assert.equal(trigger.getAttribute("tabindex"), "0")
  ctx.patch(() => (button.disabled = false))
  await sleep()
  assert.equal(trigger.hasAttribute("tabindex"), false)
})

test("a tip that repeats the control's name is not a description too", async () => {
  const { el } = mount(fixture().replace("<button>", '<button aria-label="Tip text">'))
  await sleep()
  assert.equal(el.querySelector("button").hasAttribute("aria-describedby"), false)
})

test("focus on the button inside opens the tip", async () => {
  const { el, component } = mount(fixture())
  await sleep()
  el.ownerDocument.dispatchEvent(new el.ownerDocument.defaultView.KeyboardEvent("keydown", { key: "Tab", bubbles: true }))
  el.querySelector("button").focus()
  await waitFor(() => component().api.open === true)
})

test("focus that a click moves to the button does not open the tip", async () => {
  const { el, component } = mount(fixture())
  await sleep()
  const { KeyboardEvent, MouseEvent } = el.ownerDocument.defaultView
  el.ownerDocument.dispatchEvent(new KeyboardEvent("keydown", { key: "Tab", bubbles: true }))
  el.ownerDocument.body.dispatchEvent(new MouseEvent("click", { detail: 1, bubbles: true }))
  el.querySelector("button").focus()
  await sleep(50)
  assert.equal(component().api.open, false)
})

test("a tap shows the tip around what a tap does nothing with, and a second one or one elsewhere closes it", async () => {
  const press = async (target, pointerType) => {
    const { PointerEvent, MouseEvent, Event } = target.ownerDocument.defaultView
    const down = new (PointerEvent ?? Event)("pointerdown", { bubbles: true, pointerType })
    if (down.pointerType !== pointerType) Object.defineProperty(down, "pointerType", { value: pointerType })
    target.dispatchEvent(down)
    target.dispatchEvent(new Event("pointerleave", { bubbles: true }))
    target.dispatchEvent(new MouseEvent("click", { bubbles: true, detail: 1 }))
    await sleep(20)
  }
  const plain = mount(fixture().replace("<button>Hover me</button>", "<i>62%</i>"))
  await sleep()
  const text = plain.el.querySelector("i")
  const open = () => plain.component().api.open
  await press(text, "mouse")
  assert.equal(open(), false)
  await press(text, "touch")
  assert.equal(open(), true)
  await press(text, "touch")
  assert.equal(open(), false)
  await press(text, "touch")
  await press(plain.el.ownerDocument.body, "touch")
  assert.equal(open(), false)

  const button = mount(fixture())
  await sleep()
  await press(button.el.querySelector("button"), "touch")
  assert.equal(button.component().api.open, false)
})

test("Escape closes the tip, and the focus stays on the button", async () => {
  const { el, component } = mount(fixture())
  await sleep()
  const { KeyboardEvent } = el.ownerDocument.defaultView
  const button = el.querySelector("button")
  button.dispatchEvent(new KeyboardEvent("keydown", { key: "Tab", bubbles: true }))
  button.focus()
  await waitFor(() => component().api.open === true)
  button.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }))
  await waitFor(() => component().api.open === false)
  assert.equal(content(el).hidden, true)
  assert.equal(el.ownerDocument.activeElement, button)
})

for (const [name, inner] of Object.entries({ button: "<button>Hover me</button>", ...OTHERS })) {
  test(`around ${name}, a tip whose text goes away closes and leaves nothing behind`, async () => {
    const ctx = mount(fixture().replace("<button>Hover me</button>", inner))
    const { el, component } = ctx
    await sleep()
    openTooltip(el)
    await waitFor(() => component().api.open === true)

    ctx.patch(() => (content(el).textContent = "\n  "))
    await waitFor(() => component().api.open === false)
    openTooltip(el)
    await sleep(30)
    assert.equal(component().api.open, false)
    assert.equal(el.querySelector("[aria-describedby]"), null)
    assert.equal(el.querySelector('[data-part="trigger"]').hasAttribute("tabindex"), false)

    closeTooltip(el)
    ctx.patch(() => (content(el).textContent = "Back"))
    openTooltip(el)
    await waitFor(() => component().api.open === true)
    assert.ok(el.querySelector("[aria-describedby]"))
  })
}
