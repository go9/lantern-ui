// The questions and forms of LanternUI.Agent: what a person typed, picked and opened is theirs.
import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"
import { keydown, mountHook, sleep, type } from "./helpers/dom.mjs"
import hooks from "./helpers/agent.mjs"

const { LanternAgentApproval, LanternAgentExpired, LanternAgentChoices, LanternAgentAsk, LanternAgentAsks, LanternAgentCredentials } = hooks

// jsdom has none.
globalThis.ResizeObserver ??= class {
  observe() {}
  disconnect() {}
}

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
  globalThis.getComputedStyle = h.window.getComputedStyle
  h.$ = (selector) => h.el.querySelector(selector)
  try {
    await fn(h)
  } finally {
    h.hook.destroyed?.()
    h.hook.destroyed = null
    await sleep(60) // the focus is put somewhere a moment later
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
const card = (pages) => `<form id="c" tabindex="-1">
  <button type="button" class="lui-agent-approval-dismiss"></button>
  <div class="lui-agent-approval-pages">${pages}</div>
  <div class="lui-agent-approval-pager">
    <button type="button" data-step="back"></button><span class="lui-agent-approval-count">1/3</span>
    <button type="button" data-step="on"></button><span role="status" data-text="%{page} of %{total}"></span></div>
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
    assert.equal(h.$("[role=status]").textContent, "2 of 3")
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

test("LanternAgentApproval keeps the text when a new id makes a new field", () =>
  drive(LanternAgentApproval, card(section("a", radios("a") + `<input name="b">`)), (h) => {
    h.$("[value=y]").checked = true
    type(h.$("[name=b]"), "Peach")
    h.patch((el) => (el.querySelector("#c-a").innerHTML = radios("a") + `<input name="b">`))
    assert.equal(h.$("[name=b]").value, "Peach")
    assert.deepEqual([h.$("[value=x]").checked, h.$("[value=y]").checked], [false, true])
  }))

test("LanternAgentApproval: the focus goes to the next question, then to the card", () =>
  drive(LanternAgentApproval, three, async (h) => {
    h.$("[name=a]").focus()
    h.patch((el) => el.querySelector("#c-a").remove())
    await sleep(70)
    assert.equal(h.document.activeElement.id, "c-b")
    h.patch((el) => el.querySelector(".lui-agent-approval-pages").remove())
    await sleep(70)
    assert.equal(h.document.activeElement, h.el)
  }))

test("LanternAgentApproval: after Undo the person is on the page and with the text they left", () =>
  drive(LanternAgentApproval, three, async (h) => {
    h.$("[data-step=on]").click()
    type(h.$("[name=b]"), "Mint")
    const pages = h.$(".lui-agent-approval-pages")
    h.$("section:not([hidden])").focus()
    h.patch(() => (pages.hidden = true))
    await sleep(70)
    assert.equal(h.document.activeElement, h.el)
    h.patch(() => (pages.hidden = false))
    assert.equal(shown(h), "c-b")
    assert.equal(h.$("[name=b]").value, "Mint")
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
  }))

test("LanternAgentApproval: Skip on the last page closes the card and sends nothing", () =>
  drive(LanternAgentApproval, three, (h) => {
    let [sent, closed] = [0, 0]
    h.el.requestSubmit = () => sent++
    h.$(".lui-agent-approval-dismiss").addEventListener("click", () => closed++)
    for (const _ of [1, 2]) click(h.$("[data-step=skip]"))
    assert.deepEqual([shown(h), sent, closed], ["c-c", 0, 0])
    click(h.$("[data-step=skip]"))
    assert.deepEqual([shown(h), sent, closed], ["c-c", 0, 1])
  }))

const request = `<form tabindex="-1"><div class="lui-agent-reveal"><div></div></div><p></p><a href="#x"></a><input name="note">
  <button name="answer" value="decline"></button><button name="answer" value="approve"></button></form>`

test("LanternAgentExpired: Enter approves from the card and its field, once, and Escape does nothing", () =>
  drive(LanternAgentExpired, request, (h) => {
    const sent = []
    h.el.requestSubmit = (button) => sent.push(button.value)
    for (const target of [h.el, h.$("p"), h.$("input")]) assert.ok(keydown(target, "Enter").defaultPrevented)
    assert.deepEqual(sent, ["approve", "approve", "approve"])
    for (const target of [h.$("a"), h.$("[value=decline]"), h.$("[value=approve]")])
      assert.ok(!keydown(target, "Enter").defaultPrevented, "a control does what it does")
    for (const init of [{ repeat: true }, { metaKey: true }, { shiftKey: true }, { isComposing: true }]) keydown(h.el, "Enter", init)
    keydown(h.el, "Escape")
    keydown(h.document.body, "Enter")
    h.$("[value=approve]").disabled = true
    keydown(h.el, "Enter")
    assert.equal(sent.length, 3)
  }))

test("LanternAgentExpired: the focus stays on the card when its button goes, and never comes uninvited", () =>
  drive(LanternAgentExpired, request, async (h) => {
    h.patch((el) => el.querySelector("p").remove())
    await sleep(70)
    assert.equal(h.document.activeElement, h.document.body)
    h.$("[value=approve]").focus()
    h.patch((el) => el.querySelector("[value=approve]").remove())
    await sleep(70)
    assert.equal(h.document.activeElement, h.el)
  }))

// The app takes the whole card away.
for (const [what, next, expected] of [["what the app names", "composer", "composer"], ["what is around it", "gone", "home"]])
  test(`LanternAgentExpired: when the card goes, the focus goes to ${what}`, async () => {
    const h = mountHook(LanternAgentExpired, `<main id="home"><div>${request}</div><input id="composer"></main>`, { rootId: "home" })
    // The harness mounts on the root; mount again on the card itself.
    h.hook.destroyed()
    const el = h.document.querySelector("form")
    el.dataset.focusNext = next
    const hook = Object.assign(Object.create(LanternAgentExpired), { el })
    hook.mounted()
    el.querySelector("button").focus()
    el.parentElement.remove()
    hook.destroyed()
    await sleep(70)
    assert.equal(h.document.activeElement.id, expected)
    h.document.activeElement.blur()
    assert.ok(!h.document.querySelector("#home").hasAttribute("tabindex"))
    h.unmount()
  })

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

test("LanternAgentAsk does not send a file that was refused", () =>
  drive(LanternAgentAsk, `<form><input type="file" aria-invalid="true" data-phx-active-refs="0"><button class="lui-agent-go"></button></form>`, (h) =>
    assert.ok(h.$("button").disabled)))

test("LanternAgentAsk keeps the focus when its buttons give way", () =>
  drive(LanternAgentAsk, `<form tabindex="-1"><button class="lui-agent-go"></button></form>`, async (h) => {
    h.$("button").focus()
    h.patch((el) => el.querySelector("button").remove())
    await sleep(70)
    assert.equal(h.document.activeElement, h.el)
  }))

test("LanternAgentAsk takes the focus back from a dialog that gives it to its first control", () =>
  drive(LanternAgentAsk, `<form tabindex="-1"><button class="lui-agent-go"></button></form>`, async (h) => {
    const first = h.el.before(h.document.createElement("button")) ?? h.el.previousSibling
    h.$("button").focus()
    h.patch((el) => el.querySelector("button").remove())
    first.focus()
    await sleep(70)
    assert.equal(h.document.activeElement, h.el)
    // But not from a person who went there.
    first.focus()
    h.patch()
    await sleep(70)
    assert.equal(h.document.activeElement, first)
  }))

test("LanternAgentAsk does not send a secret along with Dismiss", () =>
  drive(LanternAgentAsk, `<form><input type="password"><button name="action"></button></form>`, (h) => {
    type(h.$("input"), "hunter2")
    submit(h.el, h.$("button"))
    assert.equal(h.$("input").value, "")
  }))

test("LanternAgentAsk waits for a reason that is asked for, and not for one that is free", () =>
  drive(LanternAgentAsk, `<form><textarea name="comment" required></textarea><button class="lui-agent-go"></button></form>`, (h) => {
    assert.ok(h.$("button").disabled)
    type(h.$("textarea"), "It is a hotfix")
    assert.ok(!h.$("button").disabled)
    h.patch((el) => {
      el.querySelector("textarea").required = false
      el.querySelector("textarea").defaultValue = " "
    })
    assert.ok(!h.$("button").disabled)
  }))

test("LanternAgentAsk leaves a button off that the server turned off", () =>
  drive(LanternAgentAsk, `<form><button class="lui-agent-go" data-off disabled></button></form>`, (h) => assert.ok(h.$("button").disabled)))

test("LanternAgentAsk wants the word before it takes a secret", () =>
  drive(LanternAgentAsk, `<form><input type="password" required><input name="confirm" pattern="pre-prod" required><button class="lui-agent-go"></button></form>`, (h) => {
    type(h.$("[type=password]"), "hunter2")
    assert.ok(h.$("button").disabled)
    type(h.$("[name=confirm]"), "pre-prox")
    assert.ok(h.$("button").disabled)
    type(h.$("[name=confirm]"), "pre-prod")
    assert.ok(!h.$("button").disabled)
  }))

test("LanternAgentAsk: Enter in the words of one's own sends those, and an option sends only itself", () =>
  drive(LanternAgentAsk, `<form><button name="answer" value="a"></button><div class="lui-agent-ask-other"><div><input name="answer_other"><button class="lui-agent-go"></button></div></div></form>`, (h) => {
    const sent = []
    h.el.requestSubmit = (button) => sent.push(button)
    keydown(h.$("input"), "Enter")
    assert.deepEqual(sent, [])
    type(h.$("input"), "Later")
    keydown(h.$("input"), "Enter")
    assert.deepEqual(sent, [h.$(".lui-agent-go")])
    submit(h.el, h.$(".lui-agent-go"))
    assert.equal(h.$("input").value, "Later")
    submit(h.el, h.$("[name=answer]"))
    assert.equal(h.$("input").value, "")
  }))

test("LanternAgentAsk sends the answer that the agent recommends in one press", () =>
  drive(LanternAgentAsk, `<form><button type="button" data-answer="Peach"></button><input name="answer"><button class="lui-agent-go"></button></form>`, (h) => {
    let sent = 0
    h.el.requestSubmit = () => sent++
    click(h.$("[data-answer]"))
    assert.equal(sent, 1)
    assert.equal(h.$("input").value, "Peach")
  }))

test("LanternAgentChoices takes no more than the most, and no fewer than the least", () =>
  drive(LanternAgentChoices, `<fieldset data-min="2" data-max="2">${[1, 2, 3].map((i) => `<input type="checkbox" value="${i}">`).join("")}<p class="lui-agent-choices-hint">Pick 2</p></fieldset>`, (h) => {
    const boxes = [...h.el.querySelectorAll("input")]
    const pick = (box) => {
      box.checked = !box.checked
      box.dispatchEvent(new h.window.Event("input", { bubbles: true }))
    }
    pick(boxes[1])
    assert.equal(boxes[0].validationMessage, "Pick 2")
    pick(boxes[2])
    assert.ok(boxes[0].disabled && !boxes[1].disabled)
    boxes[0].disabled = false // a patch
    h.hook.updated()
    assert.ok(boxes[0].disabled)
    pick(boxes[2])
    assert.ok(!boxes[0].disabled)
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

test("LanternAgentAsks: after the last question the focus goes to what the app names, or to what is said then", async () => {
  for (const named of [true, false])
    await drive(LanternAgentAsks, `<div><div class="lui-agent-asks-deck">${ask("a", 0)}</div><input id="composer"></div>`, async (h) => {
      if (named) h.el.dataset.focusNext = "composer"
      h.$("[name=a]").focus()
      h.patch((el) => {
        el.querySelector("#a").setAttribute("data-leaving", "")
        el.firstElementChild.insertAdjacentHTML("beforeend", `<div class="lui-agent-asks-empty" tabindex="-1"></div>`)
      })
      await sleep(200)
      assert.equal(h.document.activeElement, h.$(named ? "#composer" : ".lui-agent-asks-empty"))
    })
})

test("LanternAgentAsks takes Escape before a dialog around it, and only while it has something to fold", () =>
  drive(LanternAgentAsks, deck, (h) => {
    let closed = 0
    h.document.addEventListener("keydown", () => closed++, true)
    keydown(h.$("[name=a]"), "Escape")
    assert.deepEqual([h.el.hasAttribute("data-folded"), closed], [true, 0])
    keydown(h.$(".lui-agent-asks-pill"), "Escape")
    assert.equal(closed, 1)
    h.hook.destroyed()
    keydown(h.$("[name=a]"), "Escape")
    assert.equal(closed, 2)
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
test("LanternAgentCredentials leaves Enter to the form", () =>
  drive(LanternAgentCredentials, keys, (h) => assert.ok(!keydown(h.$("input"), "Enter").defaultPrevented)))

test("LanternAgentCredentials keeps the focus while the keys are tried", () =>
  drive(LanternAgentCredentials, keys.replace("<form", `<form tabindex="-1"`), async (h) => {
    h.$("button").focus()
    h.patch((el) => {
      el.dataset.state = "checking"
      el.querySelector("button").remove()
    })
    await sleep(70)
    assert.equal(h.document.activeElement, h.el)
  }))

test("LanternAgentCredentials: after Replace the focus waits for the first field, and goes nowhere before", () =>
  drive(LanternAgentCredentials, keys.replace("<form", `<form tabindex="-1"`).replace("editing", "connected"), async (h) => {
    h.$("button").focus()
    submit(h.el, h.$("button"))
    const seen = []
    h.document.addEventListener("focusin", ({ target }) => seen.push(target.name || target.tagName))
    h.$("input").style.visibility = "hidden" // the fold still opens
    h.patch((el) => {
      el.dataset.state = "editing"
      el.querySelector("button").remove()
    })
    await sleep(70)
    h.$("input").style.visibility = ""
    await sleep(70)
    assert.deepEqual(seen, ["token"])
  }))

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
    h.$("[name=token]").focus()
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

// jsdom has no layout, so these read the rules.
const css = (name) => readFileSync(new URL(`../../assets/agent/${name}.css`, import.meta.url), "utf8")
test("agent_ask has a width of its own in a dialog or a column that fits its content", () => {
  const boxes = css("agent_ask").match(/[^}]*\{[^}]*container-type: inline-size[^}]*\}/g)
  assert.equal(boxes.length, 2)
  for (const box of boxes) assert.match(box, /contain-intrinsic-inline-size: min\(30rem, 75vw\)/)
})
test("approval_expired: long buttons go below the countdown", () => {
  assert.match(css("approval_expired"), /\.lui-agent-expired-foot \{[^}]*flex-wrap: wrap/)
})
