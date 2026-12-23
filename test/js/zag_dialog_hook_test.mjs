// Behavioural tests for the Zag-driven dialog (`assets/js/zag/dialog.js`),
// serving `modal/1` (and `alert_dialog/1`, which composes it).
//
// Fixtures mirror the `modal` HEEx output: `data-zag` root, Zag anatomy
// (`data-scope="dialog"` + `data-part`), `lui-*` styling untouched. The
// `LanternUI.open_dialog/close_dialog` contracts (DOM `lantern:dialog:*`
// dispatches + server push_events) and server `data-open` ownership are
// covered here.

import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { dismissOutside, mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"

const { LanternZagDialog } = await import("../../assets/js/zag/dialog.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).forEach((m) => m.unmount())
})

function fixture({
  id = "confirm",
  role = "dialog",
  open = false,
  outside = true,
  extraRoot = "",
} = {}) {
  // `data-open` mirrors the server render (`data-open={@open || nil}`):
  // present only when the server asserts open.
  const serverOpen = open ? `data-open=""` : ""
  // Mirrors `Modal.modal` HEEx: `hidden={!@open}` lives on the ROOT, never
  // on the content — Zag owns both after mount.
  return `
  <div id="${id}" data-zag
    ${serverOpen} data-close-on-outside="${outside}" ${extraRoot}${open ? "" : " hidden"}>
    <div data-scope="dialog" data-part="backdrop" class="lui-modal-backdrop"></div>
    <div data-scope="dialog" data-part="positioner">
      <div data-scope="dialog" data-part="content" class="lui-modal-panel" role="${role}" aria-modal="true" aria-labelledby="confirm-title">
        <button type="button" data-scope="dialog" data-part="close-trigger" class="lui-modal-close" aria-label="Close">x</button>
        <h2 id="confirm-title">Delete 3 objects?</h2>
        <button type="button" class="confirm">Delete</button>
      </div>
    </div>
  </div>`
}

function mount(html, opts = {}) {
  const execJS = []
  const ctx = mountZag(LanternZagDialog, html, {
    rootId: "confirm",
    componentKey: "__lanternDialog",
    liveSocket: { execJS: (el, cmd) => execJS.push(cmd) },
    ...opts,
  })
  mounts.push(ctx)
  return { ...ctx, execJS }
}

const content = (el) => el.querySelector('[data-part="content"]')
// Visibility is the ROOT `hidden` (what the server renders) AND the content
// `hidden` (what Zag spreads): both must agree with machine state (#3448).
const assertVisibility = (el, open) => {
  assert.equal(el.hidden, !open, `root hidden should be ${!open}`)
  assert.equal(content(el).hidden, !open, `content hidden should be ${!open}`)
}
const openDialog = (el) =>
  el.dispatchEvent(new el.ownerDocument.defaultView.CustomEvent("lantern:dialog:open", { bubbles: true }))
const closeDialog = (el) =>
  el.dispatchEvent(new el.ownerDocument.defaultView.CustomEvent("lantern:dialog:close", { bubbles: true }))

test("lantern:dialog:open/close DOM events drive the machine (open_dialog/close_dialog contract)", async () => {
  const { el, component } = mount(fixture())
  await sleep()

  assert.equal(component().api.open, false)
  assertVisibility(el, false)

  openDialog(el)
  await waitFor(() => component().api.open === true)
  assertVisibility(el, true)

  el.querySelector('[data-part="close-trigger"]').click()
  await waitFor(() => component().api.open === false)
  assertVisibility(el, false)

  // Closing twice is a no-op, never an error.
  closeDialog(el)
  await sleep()
  assert.equal(component().api.open, false)
})

test("server push open/close honors the id (LanternUI.open_dialog(socket, id) contract)", async () => {
  const { el, component, serverPush } = mount(fixture())
  await sleep()

  serverPush("lantern:dialog:open", { id: "other" })
  await sleep()
  assert.equal(component().api.open, false)

  serverPush("lantern:dialog:open", { id: "confirm" })
  await waitFor(() => component().api.open === true)

  serverPush("lantern:dialog:close", { id: "confirm" })
  await waitFor(() => component().api.open === false)
  assertVisibility(el, false)
})

test("Escape closes", async () => {
  const { el, component, document } = mount(fixture())
  await sleep()

  openDialog(el)
  await waitFor(() => component().api.open === true)

  document.dispatchEvent(new document.defaultView.KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }))
  await waitFor(() => component().api.open === false)
})

test("prevent_closing blocks Escape", async () => {
  const { el, component, document } = mount(
    fixture({ extraRoot: `data-prevent-closing` })
  )
  await sleep()

  openDialog(el)
  await waitFor(() => component().api.open === true)

  document.dispatchEvent(new document.defaultView.KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }))
  await sleep(50)
  assert.equal(component().api.open, true)
})

test("server data-open patch re-opens; withdrawing it closes silently (no on_close, no push)", async () => {
  const ctx = mount(
    fixture({ extraRoot: `data-on-change="dlg_changed" data-on-close="[[&quot;hide&quot;,{}]]"` })
  )
  const { el, component, pushEvent, execJS } = ctx
  await sleep()

  // Server asserts open: re-opens.
  ctx.patch((root) => root.setAttribute("data-open", ""))
  await waitFor(() => component().api.open === true)
  assertVisibility(el, true)

  // Server withdraws open: closes, silently — the server already knows.
  ctx.patch((root) => root.removeAttribute("data-open"))
  await waitFor(() => component().api.open === false)
  assertVisibility(el, false)
  assert.deepEqual(pushEvent, [])
  assert.deepEqual(execJS, [])
})

test("client close runs on_close and pushes; opening runs nothing", async () => {
  const { el, pushEvent, execJS } = mount(
    fixture({
      extraRoot: `data-on-change="dlg_changed" data-on-close="CLOSE-CMD"`,
    })
  )
  await sleep()

  openDialog(el)
  await sleep(50)
  assert.deepEqual(execJS, [])

  closeDialog(el)
  await sleep(50)
  assert.deepEqual(execJS, ["CLOSE-CMD"])
  assert.deepEqual(pushEvent, [
    { event: "dlg_changed", payload: { id: "confirm", open: true } },
    { event: "dlg_changed", payload: { id: "confirm", open: false } },
  ])
})

test("outside pointerdown dismisses a dismissible modal", async () => {
  const { el, component, document } = mount(fixture())
  await sleep()

  openDialog(el)
  await waitFor(() => component().api.open === true)

  await dismissOutside(document, () => component().api.open)
  assertVisibility(el, false)
})

test("initial-focus selector resolves to the machine's focus target", async () => {
  // jsdom reports nothing tabbable, so Zag's focus trap cannot move
  // `activeElement` here — assert the wiring instead: the selector maps to
  // the machine's `initialFocusEl`. (Real-browser focusing is Zag core.)
  const { dialogLayoutProps } = await import("../../assets/js/zag/dialog.js")
  const { el } = mount(fixture({ extraRoot: `data-initial-focus=".confirm"` }))
  await sleep()

  const target = dialogLayoutProps(el).initialFocusEl()
  assert.equal(target, el.querySelector(".confirm"))
})

test("the server's role and name survive opening and patches", async () => {
  const ctx = mount(fixture({ role: "alertdialog" }))
  await sleep()
  openDialog(ctx.el)
  await waitFor(() => ctx.component().api.open === true)
  ctx.patch((root) => root.setAttribute("data-placement", "top"))
  await sleep()

  assert.equal(content(ctx.el).getAttribute("role"), "alertdialog")
  assert.equal(content(ctx.el).getAttribute("aria-labelledby"), "confirm-title")
  assert.equal(content(ctx.el).hasAttribute("aria-label"), false)
  assert.equal(content(ctx.el).hasAttribute("aria-describedby"), false)
})

test("without a name from the server, the first heading inside is the name", async () => {
  const ctx = mount(fixture().replace(' aria-labelledby="confirm-title"', ""))
  await sleep()
  openDialog(ctx.el)
  await sleep()
  assert.equal(content(ctx.el).getAttribute("aria-label"), "Delete 3 objects?")
  // The server does not render it, so a patch takes it away, and may bring another heading.
  ctx.patch(() => {
    content(ctx.el).removeAttribute("aria-label")
    ctx.el.querySelector("h2").textContent = "Delete 4 objects?"
  })
  assert.equal(content(ctx.el).getAttribute("aria-label"), "Delete 4 objects?")
})
