import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { mountHook, press } from "./helpers/dom.mjs"
import { LanternSecretDialog } from "../../assets/js/hooks/secret_dialog.js"
import { HIDE_AFTER, LanternCopy, LanternSecret } from "../../assets/js/hooks/copy_button.js"

let ctx
afterEach(() => {
  ctx.unmount()
  mock.timers.reset()
})

const copy = `<span data-value="sk_1" data-copied-text="Copied" data-failed-text="Could not copy" class="lui-copy">
  <button aria-label="Copy"><i></i></button><span role="status"></span></span>`
const settle = () => new Promise((resolve) => setImmediate(resolve))

function mount({ clipboard, execCommand } = {}) {
  mock.timers.enable({ apis: ["setTimeout"] })
  ctx = mountHook(LanternCopy, copy)
  Object.defineProperty(globalThis, "navigator", { value: { clipboard }, configurable: true, writable: true })
  ctx.document.execCommand = execCommand
  return ctx.el
}
const status = () => ctx.el.querySelector("[role=status]").textContent
const click = async () => {
  ctx.el.querySelector("button").focus()
  ctx.el.querySelector("i").dispatchEvent(new ctx.window.MouseEvent("click", { bubbles: true }))
  await settle()
}

test("copies, says so for two seconds, also over a patch", async () => {
  const written = []
  const el = mount({ clipboard: { writeText: async (text) => written.push(text) } })
  await click()
  assert.deepEqual(written, ["sk_1"])
  assert.equal(status(), "Copied")
  el.removeAttribute("data-copied") // what a patch does
  ctx.hook.updated()
  assert.ok(el.hasAttribute("data-copied"))
  mock.timers.tick(2000)
  assert.equal(status(), "")
  assert.ok(!el.hasAttribute("data-copied"))
})

for (const [why, clipboard] of [["there is none", undefined], ["it refuses", { writeText: async () => { throw new Error("NotAllowed") } }]]) {
  test(`copies a selection when the clipboard fails: ${why}`, async () => {
    let selected
    const el = mount({ clipboard, execCommand: () => { selected = ctx.document.activeElement.value; return true } })
    await click()
    assert.equal(selected, "sk_1")
    assert.equal(status(), "Copied")
    assert.equal(el.querySelector("textarea"), null)
    assert.equal(ctx.document.activeElement, el.querySelector("button"))
  })
}

test("does not claim to have copied when nothing worked", async () => {
  const el = mount({ execCommand: () => false })
  await click()
  assert.equal(status(), "Could not copy")
  assert.ok(!el.hasAttribute("data-copied"))
})

test("a secret shows on demand, survives a patch, and hides after a time", () => {
  mock.timers.enable({ apis: ["setTimeout"] })
  ctx = mountHook(LanternSecret, `<div><code><span data-part="secret"></span><span data-part="hidden">Hidden</span></code>
    <button data-part="show" aria-pressed="false"></button>${copy}</div>`)
  const [secret, hidden, button] = ["secret", "hidden", "show"].map((part) => ctx.el.querySelector(`[data-part=${part}]`))
  const state = () => [secret.textContent, hidden.hidden, button.getAttribute("aria-pressed")]

  button.click()
  assert.deepEqual(state(), ["sk_1", true, "true"])
  secret.textContent = ""
  hidden.hidden = false
  button.setAttribute("aria-pressed", "false")
  ctx.hook.updated()
  assert.deepEqual(state(), ["sk_1", true, "true"])

  mock.timers.tick(HIDE_AFTER)
  assert.deepEqual(state(), ["", false, "false"])
  button.click()
  button.click()
  assert.deepEqual(state(), ["", false, "false"])
  ctx.el.querySelector(".lui-copy button").click() // copying does not show it
  assert.deepEqual(state(), ["", false, "false"])
})

test("without a value the button is off and copies nothing", async () => {
  const written = []
  const el = mount({ clipboard: { writeText: async (text) => written.push(text) } })
  delete el.dataset.value
  el.querySelector("button").disabled = true
  await click()
  assert.deepEqual(written, [])
  assert.equal(status(), "")
})

test("Enter and Space copy, and show the secret", async () => {
  const written = []
  const el = mount({ clipboard: { writeText: async (text) => written.push(text) } })
  for (const key of ["Enter", " "]) press(el.querySelector("button"), key)
  await settle()
  assert.deepEqual(written, ["sk_1", "sk_1"])
  ctx.unmount()

  ctx = mountHook(LanternSecret, `<div><code><span data-part="secret"></span><span data-part="hidden">Hidden</span></code>
    <button data-part="show" aria-pressed="false"></button>${copy}</div>`)
  const show = ctx.el.querySelector("[data-part=show]")
  press(show, "Enter")
  assert.equal(show.getAttribute("aria-pressed"), "true")
  press(show, " ")
  assert.equal(show.getAttribute("aria-pressed"), "false")
})

const reveal = (answer) => {
  mock.timers.enable({ apis: ["setTimeout"] })
  ctx = mountHook(LanternSecret, `<div data-reveal="reveal" data-failed-text="Try again" phx-value-id="7"><code>
    <span data-part="secret"></span><span data-part="hidden">Hidden</span><span data-part="error"></span></code>
    <button data-part="show" aria-pressed="false"></button>${copy.replace("sk_1", "")}</div>`)
  const asked = []
  ctx.hook.pushEvent = async (event, params) => (asked.push([event, params]), answer())
  const text = (part) => ctx.el.querySelector(`[data-part=${part}]`).textContent
  return { asked, text, show: () => ctx.el.querySelector("[data-part=show]").click() }
}

test("on_reveal asks the server, and forgets the value when it hides", async () => {
  const { asked, text, show } = reveal(() => ({ value: "pw" }))
  show()
  await settle()
  assert.deepEqual(asked, [["reveal", { id: "7" }]])
  assert.equal(text("secret"), "pw")
  mock.timers.tick(HIDE_AFTER)
  assert.equal(text("secret"), "")
  assert.equal(ctx.hook.value, null)
})

test("on_reveal copies without showing", async () => {
  const { text } = reveal(() => ({ value: "pw" }))
  assert.equal(await ctx.el.querySelector(".lui-copy").__lanternText(), "pw")
  assert.equal(text("secret"), "")
})

for (const [why, answer, says] of [
  ["it says no", () => ({ error: "Only owners" }), "Only owners"],
  ["it has no reply", () => ({}), "Try again"],
  ["there is no connection", () => { throw new Error("offline") }, "Try again"],
]) {
  test(`on_reveal says why there is no value: ${why}`, async () => {
    const { text, show } = reveal(answer)
    show()
    await settle()
    assert.equal(text("error"), says)
    assert.equal(ctx.el.querySelector("[data-part=hidden]").hidden, true)
    assert.equal(ctx.el.querySelector("[data-part=show]").getAttribute("aria-pressed"), "false")
  })
}

test("a secret_dialog shows its own secret, opens, and forgets it when it closes", async () => {
  ctx = mountHook(LanternSecretDialog, `<div id="key" hidden phx-hook="LanternModal"><div id="box"><code data-secret></code>${copy}</div></div>`, { rootId: "box" })
  const dialog = ctx.document.getElementById("key")
  const secret = ctx.el.querySelector("code")
  dialog.addEventListener("lantern:dialog:open", () => { dialog.hidden = false })
  ctx.serverPush("lantern:secret", { id: "other", value: "no" })
  assert.equal(secret.textContent, "")
  ctx.serverPush("lantern:secret", { id: "key", value: "a\nb" })
  assert.equal(secret.textContent, "a\nb")
  assert.equal(dialog.hidden, false)
  await settle()
  dialog.hidden = true
  await settle()
  assert.equal(secret.textContent, "")
})
