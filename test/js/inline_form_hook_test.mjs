import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook, sleep } from "./helpers/dom.mjs"
import { claimEscape, leaveLayer } from "../../assets/js/layer.js"
import { LanternInlineForm } from "../../assets/js/hooks/inline_form.js"
import { LanternSecretDialog } from "../../assets/js/secret_dialog.js"

let ctx, $
afterEach(() => ctx.unmount())

const buttons = `<button data-part="submit">Go</button><button type="button" data-part="cancel" id="cancel">No</button>`
function mount({ fields = "", answer } = {}) {
  ctx = mountHook(
    { ...LanternInlineForm, mounted() { document.getElementById("opener").focus(); LanternInlineForm.mounted.call(this) } },
    `<main><button id="opener"></button><section><a id="near" href="#"></a><div id="list"></div>
     <form id="f" ${answer ? `data-answer="${answer}"` : ""}>${fields}${buttons}</form></section></main>`,
    { rootId: "f" },
  )
  $ = (id) => ctx.document.getElementById(id)
  ctx.cancelled = 0
  $("cancel").addEventListener("click", () => ctx.cancelled++)
}
const focused = () => ctx.document.activeElement.id
const key = (name, on, more) => {
  const event = new ctx.window.KeyboardEvent("keydown", { key: name, bubbles: true, cancelable: true, composed: true, ...more })
  on.dispatchEvent(event)
  return event
}
const leave = () => {
  ctx.el.remove()
  ctx.hook.destroyed()
}

test("the first field has the focus, or the safe answer of a question", () => {
  mount({ fields: `<input type="hidden"><input id="name">` })
  assert.equal(focused(), "name")
  ctx.unmount()
  mount()
  assert.equal(focused(), "cancel")
})

test("Escape cancels once, and nothing around it hears it", () => {
  mount({ fields: `<input id="name">` })
  let heard = 0
  ctx.document.addEventListener("keydown", () => heard++)
  assert.ok(key("Escape", $("name")).defaultPrevented)
  assert.equal(ctx.cancelled, 1)
  assert.equal(heard, 0)
  key("Escape", $("name"), { isComposing: true })
  key("Escape", $("opener"))
  key("a", $("name"))
  assert.equal(ctx.cancelled, 1)
})

test("Escape belongs to a list that is open in it", () => {
  mount({ fields: `<input id="name">` })
  claimEscape($("list"))
  key("Escape", $("name"))
  assert.equal(ctx.cancelled, 0)
  leaveLayer($("list"))
  key("Escape", $("name"))
  assert.equal(ctx.cancelled, 1)
})

test("the focus goes back to what opened it, or near it", () => {
  mount({ fields: `<input id="name">` })
  leave()
  assert.equal(focused(), "opener")
  ctx.unmount()
  mount({ fields: `<input id="name">` })
  $("opener").remove()
  leave()
  assert.equal(focused(), "near")
})

test("people who went on keep their place", () => {
  mount({ fields: `<input id="name">` })
  $("near").focus()
  leave()
  assert.equal(focused(), "near")
})

test("the button unlocks on the exact name, also over a patch and after a refusal", () => {
  mount({ fields: `<input id="name" name="confirm">`, answer: "Website" })
  const go = ctx.document.querySelector("[data-part=submit]")
  const type = (text) => {
    $("name").value = text
    $("name").dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  }
  assert.ok(go.disabled)
  type("website")
  assert.ok(go.disabled)
  type("Website")
  assert.equal(go.disabled, false)
  ctx.el.dispatchEvent(new ctx.window.Event("submit"))
  $("name").value = ""
  $("name").setAttribute("aria-invalid", "true")
  go.disabled = true
  $("cancel").focus()
  ctx.hook.updated()
  assert.equal($("name").value, "Website")
  assert.equal(go.disabled, false)
  assert.equal(focused(), "name")
})

test("inline_secret shows what comes, forgets it when it closes, and gives the focus back", async () => {
  ctx = mountHook(
    LanternSecretDialog,
    `<main><button id="opener"></button><div id="key" class="lui-inline-secret" hidden><code data-secret></code><span id="copy" class="lui-copy"><button id="press"></button></span></div></main>`,
    { rootId: "key" },
  )
  $ = (id) => ctx.document.getElementById(id)
  const send = (secret) => ctx.serverPush("lantern:secret", secret)
  $("opener").focus()
  send({ id: "other", value: "x" })
  assert.ok(ctx.el.hidden)
  send({ id: "key", value: "s3cret" })
  assert.equal(ctx.el.hidden, false)
  assert.equal($("copy").__lanternText(), "s3cret")
  assert.equal(focused(), "press")
  ctx.el.dispatchEvent(new ctx.window.CustomEvent("lantern:dialog:close"))
  assert.ok(ctx.el.hidden)
  assert.equal(focused(), "opener")
  await sleep(0)
  assert.equal($("copy").__lanternText(), "")
})

test("inline_secret in a window has its own id, and closes alone", async () => {
  ctx = mountHook(
    LanternSecretDialog,
    `<div id="around" phx-hook="LanternModal"><div id="key" class="lui-inline-secret" hidden><code data-secret></code><span class="lui-copy"><button id="press"></button></span></div></div>`,
    { rootId: "key" },
  )
  const around = ctx.document.getElementById("around")
  let closed = 0
  around.addEventListener("lantern:dialog:close", () => closed++)
  ctx.serverPush("lantern:secret", { id: "around", value: "no" })
  assert.ok(ctx.el.hidden)
  ctx.serverPush("lantern:secret", { id: "key", value: "s3cret" })
  assert.equal(ctx.el.hidden, false)
  assert.equal(ctx.el.querySelector("[data-secret]").textContent, "s3cret")
  ctx.el.dispatchEvent(new ctx.window.CustomEvent("lantern:dialog:close", { bubbles: true }))
  assert.ok(ctx.el.hidden)
  assert.equal(closed, 0)
})

for (const hook of ["LanternModal", "LanternSheet"])
  test(`inline_secret forgets the secret when the ${hook} around it closes`, async () => {
    ctx = mountHook(
      LanternSecretDialog,
      `<div id="outer" phx-hook="${hook}"><div id="around" phx-hook="LanternModal" hidden><div id="key" class="lui-inline-secret" hidden><code data-secret></code><span class="lui-copy"><button></button></span></div></div></div>`,
      { rootId: "key" },
    )
    const [outer, around] = ["outer", "around"].map((id) => ctx.document.getElementById(id))
    const secret = () => ctx.el.querySelector("[data-secret]").textContent
    const send = () => ctx.serverPush("lantern:secret", { id: "key", value: "s3cret" })
    // The secret can be there before the window opens, which says once more that it is closed.
    send()
    around.setAttribute("hidden", "")
    await sleep(0)
    assert.equal(secret(), "s3cret")
    around.hidden = false
    await sleep(0)
    assert.equal(secret(), "s3cret")
    for (const box of [around, outer]) {
      send()
      box.hidden = true
      await sleep(0)
      assert.equal(secret(), "")
      box.hidden = false
      await sleep(0)
      assert.ok(ctx.el.hidden)
    }
  })
