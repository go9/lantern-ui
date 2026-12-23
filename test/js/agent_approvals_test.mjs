// The questions and forms of LanternUI.Agent: what a person typed, picked and opened is theirs.
import assert from "node:assert/strict"
import test from "node:test"
import { keydown, mountHook, sleep, type } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const { LanternAgentApproval, LanternAgentChoices, LanternAgentAsk, LanternAgentAsks, LanternAgentCredentials } = hooks

const drive = async (hook, html, fn) => {
  const h = mountHook(hook, html)
  // A patch as LiveView does it: the server's copy goes over every field without focus.
  h.patch = (change = () => {}) => {
    h.hook.beforeUpdate?.()
    for (const field of h.el.querySelectorAll("input, textarea")) {
      if (field === h.document.activeElement) continue
      field.checked = field.defaultChecked
      if (field.type !== "file") field.value = field.defaultValue
    }
    change(h.el)
    h.hook.updated?.()
  }
  globalThis.Event = h.window.Event
  h.$ = (selector) => h.el.querySelector(selector)
  try {
    await fn(h)
  } finally {
    h.unmount()
  }
}
const click = (el, detail = 1) => {
  const { PointerEvent, MouseEvent } = el.ownerDocument.defaultView
  if (detail) el.dispatchEvent(new (PointerEvent || MouseEvent)("pointerdown", { bubbles: true }))
  el.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, detail }))
}
const submit = (form, submitter) => {
  const event = new form.ownerDocument.defaultView.SubmitEvent("submit", { bubbles: true, cancelable: true, submitter })
  form.dispatchEvent(event)
  return event
}

const section = (id, content) => `<section id="c-${id}" tabindex="-1" hidden>${content}</section>`
const radios = (name) =>
  ["x", "y"].map((v) => `<label class="lui-agent-choice"><input type="radio" name="${name}" value="${v}"></label>`).join("")
const card = (pages) => `<form id="c">
  <div class="lui-agent-approval-pages">${pages}</div>
  <div class="lui-agent-approval-pager">
    <button type="button" data-step="back"></button><span class="lui-agent-approval-count">1/3</span>
    <button type="button" data-step="on"></button><span class="lui-agent-approval-status"></span></div>
  <button type="button" data-step="skip" class="lui-agent-approval-skip"></button>
  <button type="button" data-step="next" class="lui-agent-approval-next"></button>
  <button type="submit" class="lui-agent-approval-send"></button></form>`
const three = card(section("a", radios("a")) + section("b", `<input name="b">`) + section("c", radios("c")))
const shown = (h) => [...h.el.querySelectorAll("section:not([hidden])")].map((s) => s.id).join()

test("LanternAgentApproval turns the pages and says where it is", () =>
  drive(LanternAgentApproval, three, (h) => {
    assert.equal(shown(h), "c-a")
    assert.ok(h.$("[data-step=back]").disabled)
    click(h.$("[data-step=on]"))
    assert.equal(shown(h), "c-b")
    assert.equal(h.$(".lui-agent-approval-count").textContent, "2/3")
    assert.equal(h.$(".lui-agent-approval-status").textContent, "2 of 3")
    click(h.$("[data-step=skip]"))
    assert.equal(shown(h), "c-c")
    assert.equal(h.document.activeElement.id, "c-c")
    assert.ok(h.$("[data-step=on]").disabled && h.el.hasAttribute("data-last"))
    click(h.$("[data-step=back]"))
    assert.equal(shown(h), "c-b")
  }))

test("LanternAgentApproval waits for an answer before Continue", () =>
  drive(LanternAgentApproval, three, (h) => {
    const next = h.$(".lui-agent-approval-next")
    click(h.$("[data-step=on]"))
    assert.ok(next.disabled)
    type(h.$("[name=b]"), "Peach")
    assert.ok(!next.disabled)
    click(next)
    assert.equal(shown(h), "c-c")
  }))

test("LanternAgentApproval keeps the page and the text when the list changes", () =>
  drive(LanternAgentApproval, three, (h) => {
    click(h.$("[data-step=on]"))
    type(h.$("[name=b]"), "Peach")
    h.patch((el) => {
      const pages = el.querySelector(".lui-agent-approval-pages")
      pages.insertAdjacentHTML("afterbegin", section("new", radios("new")))
    })
    assert.equal(shown(h), "c-b")
    assert.equal(h.$("[name=b]").value, "Peach")
    assert.equal(h.$(".lui-agent-approval-count").textContent, "3/4")
    h.patch((el) => el.querySelector("#c-b").remove())
    assert.equal(shown(h), "c-c")
  }))

test("LanternAgentApproval lets the server write a new value", () =>
  drive(LanternAgentApproval, three, (h) => {
    type(h.$("[name=b]"), "Peach")
    h.patch((el) => {
      el.querySelector("[name=b]").setAttribute("value", "Plum")
      el.querySelector("[name=b]").value = "Plum"
    })
    assert.equal(h.$("[name=b]").value, "Plum")
  }))

test("LanternAgentApproval goes on after a click on a choice, not after an arrow key, and never sends", () =>
  drive(LanternAgentApproval, three, async (h) => {
    let sent = 0
    h.el.requestSubmit = () => sent++
    const pick = (selector, detail) => {
      h.$(selector).checked = true
      click(h.$(selector), detail)
    }
    keydown(h.$("[name=a]"), "ArrowDown")
    pick("[name=a]", 0)
    await sleep(550)
    assert.equal(shown(h), "c-a")
    pick("[name=a]")
    await sleep(550)
    assert.equal(shown(h), "c-b")
    click(h.$("[data-step=on]"))
    pick("[name=c]")
    await sleep(550)
    assert.equal(shown(h), "c-c")
    assert.equal(sent, 0)
    click(h.$("[data-step=skip]"))
    assert.equal(sent, 1)
  }))

test("LanternAgentApproval: Enter goes on, and only sends on the last page", () =>
  drive(LanternAgentApproval, three, (h) => {
    const send = h.$(".lui-agent-approval-send")
    assert.ok(submit(h.el, send).defaultPrevented)
    assert.equal(shown(h), "c-b")
    submit(h.el, send)
    assert.ok(!submit(h.el, send).defaultPrevented)
  }))

test("LanternAgentChoices: a choice and words of one's own take each other back", () =>
  drive(LanternAgentChoices, `<fieldset>${radios("a")}<input type="text"></fieldset>`, (h) => {
    const [radio, other] = [h.$("[type=radio]"), h.$("[type=text]")]
    radio.checked = true
    type(other, "Boat")
    assert.ok(!radio.checked)
    radio.checked = true
    radio.dispatchEvent(new h.window.Event("input", { bubbles: true }))
    assert.equal(other.value, "")
  }))

test("LanternAgentAsk sends an answer only when there is one, and keeps it over a patch", () =>
  drive(LanternAgentAsk, `<form><input name="answer"><button class="lui-agent-go"></button></form>`, (h) => {
    assert.ok(h.$("button").disabled)
    type(h.$("input"), "Peach")
    assert.ok(!h.$("button").disabled)
    h.patch((el) => (el.querySelector("button").disabled = true))
    assert.equal(h.$("input").value, "Peach")
    assert.ok(!h.$("button").disabled)
  }))

test("LanternAgentAsk can send at once when the buttons are the answer", () =>
  drive(LanternAgentAsk, `<form><button class="lui-agent-go"></button></form>`, (h) => assert.ok(!h.$("button").disabled)))

test("LanternAgentAsk knows a file by what LiveView keeps of it", () =>
  drive(LanternAgentAsk, `<form><input type="file"><button class="lui-agent-go"></button></form>`, (h) => {
    assert.ok(h.$("button").disabled)
    h.patch((el) => el.querySelector("input").setAttribute("data-phx-active-refs", "0"))
    assert.ok(!h.$("button").disabled)
  }))

test("LanternAgentAsk does not send a secret along with Dismiss", () =>
  drive(LanternAgentAsk, `<form><input type="password"><button name="action"></button></form>`, (h) => {
    type(h.$("input"), "hunter2")
    submit(h.el, h.$("button"))
    assert.equal(h.$("input").value, "")
  }))

const ask = (id, depth) => `<div class="lui-agent-asks-card" id="${id}" data-depth="${depth}">
  <div tabindex="-1"><input name="${id}"><button data-fold></button></div><button class="lui-agent-asks-front"></button></div>`
const deck = `<div><div class="lui-agent-asks-deck">${ask("a", 0)}${ask("b", 1)}${ask("c", 2)}
  <button class="lui-agent-asks-pill"></button></div></div>`
const depths = (h) => [...h.el.querySelectorAll(".lui-agent-asks-card")].map((c) => c.id + c.dataset.depth).join(" ")

test("LanternAgentAsks: only the front question can be reached, and another one can come forward", () =>
  drive(LanternAgentAsks, deck, (h) => {
    const inert = () => [...h.el.querySelectorAll(".lui-agent-asks-card > div")].map((d) => !!d.inert)
    assert.deepEqual(inert(), [false, true, true])
    click(h.$("#c .lui-agent-asks-front"))
    assert.equal(depths(h), "a2 b1 c0")
    assert.deepEqual(inert(), [true, true, false])
    assert.equal(h.document.activeElement, h.$("#c > div"))
  }))

test("LanternAgentAsks: a new question goes to the back, wherever the server puts it", () =>
  drive(LanternAgentAsks, deck, async (h) => {
    click(h.$("#b .lui-agent-asks-front"))
    h.patch((el) => el.firstElementChild.insertAdjacentHTML("afterbegin", ask("new", 0)))
    await sleep(1)
    assert.equal(depths(h), "new3 a1 b0 c2")
  }))

test("LanternAgentAsks: when the front question leaves, the next one comes and gets the focus", () =>
  drive(LanternAgentAsks, deck, async (h) => {
    h.$("[name=a]").focus()
    h.patch((el) => el.querySelector("#a").setAttribute("data-leaving", ""))
    await sleep(160)
    assert.equal(depths(h), "a0 b0 c1")
    assert.ok(h.$("#a").hidden)
    assert.equal(h.document.activeElement, h.$("#b > div"))
  }))

test("LanternAgentAsks folds away with the arrow and Escape, and a patch leaves it folded", () =>
  drive(LanternAgentAsks, deck, (h) => {
    const folded = () => h.el.hasAttribute("data-folded")
    click(h.$("#a [data-fold]"))
    assert.ok(folded())
    assert.equal(h.document.activeElement, h.$(".lui-agent-asks-pill"))
    h.patch()
    assert.ok(folded())
    click(h.$(".lui-agent-asks-pill"))
    assert.ok(!folded())
    keydown(h.$("[name=a]"), "Escape")
    assert.ok(folded())
  }))

const key = (name, data) =>
  `<div class="lui-agent-credential-key" ${data}><input name="${name}"></div>`
const keys = `<form data-state="editing">${key("token", `data-prefix="xoxb-"`)}${key("secret", `data-pattern="[a-f0-9]{4}"`)}
  <button name="action" value="replace"></button></form>`
const paste = (h, name, text) => {
  const event = new h.window.Event("paste", { bubbles: true, cancelable: true })
  event.clipboardData = { getData: () => text }
  h.$(`[name=${name}]`).dispatchEvent(event)
  return event.defaultPrevented
}
const values = (h) => [...h.el.querySelectorAll("input")].map((i) => i.value)

test("LanternAgentCredentials moves a key to the field it belongs to", () =>
  drive(LanternAgentCredentials, keys, (h) => {
    assert.ok(paste(h, "secret", " xoxb-12 "))
    assert.deepEqual(values(h), ["xoxb-12", ""])
    assert.ok("moved" in h.$(".lui-agent-credential-key").dataset)
    assert.equal(h.document.activeElement.name, "token")
    assert.ok(paste(h, "token", "beef"))
    assert.deepEqual(values(h), ["xoxb-12", "beef"])
    assert.ok(!paste(h, "token", "xoxb-99"), "the browser pastes what is in the right place")
    assert.ok(!paste(h, "token", "something else"))
  }))

test("LanternAgentCredentials keeps keys while they are tried and drops them once connected", () =>
  drive(LanternAgentCredentials, keys, (h) => {
    type(h.$("[name=token]"), "xoxb-12")
    h.patch((el) => (el.dataset.state = "checking"))
    assert.deepEqual(values(h), ["xoxb-12", ""])
    h.patch((el) => (el.dataset.state = "connected"))
    assert.deepEqual(values(h), ["", ""])
  }))

test("LanternAgentCredentials sends no keys with Cancel", () =>
  drive(LanternAgentCredentials, keys, (h) => {
    type(h.$("[name=token]"), "xoxb-12")
    submit(h.el, h.$("button"))
    assert.deepEqual(values(h), ["", ""])
  }))

test("LanternAgentCredentials: after a refusal the focus is on the wrong key, until it changes", () =>
  drive(LanternAgentCredentials, keys, async (h) => {
    type(h.$("[name=secret]"), "no")
    submit(h.el)
    h.patch((el) => el.querySelector("[name=secret]").setAttribute("aria-invalid", "true"))
    await sleep(70)
    assert.equal(h.document.activeElement.name, "secret")
    const { dataset } = h.$(".lui-agent-credential-key:nth-of-type(2)")
    assert.ok(!("edited" in dataset))
    type(h.$("[name=secret]"), "beef")
    h.patch()
    assert.ok("edited" in dataset)
  }))
