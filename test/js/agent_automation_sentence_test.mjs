// LanternAgentAutomationSentence: what it offers, what the server hears, and what a patch may not touch.
import assert from "node:assert/strict"
import { test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import hooks from "./helpers/agent.mjs"

const OPTIONS = [
  ["review", "a review comes in", "when"],
  ["order", "an order ships", "when"],
  ["melted", "melted", "mentioning"],
  ["mail", "send an email", ","],
  ["ops", "#shop-ops", ""],
  ["daily", "every day at 8 am", ""],
  ["monday", "every Monday", ""],
]

const HTML = `<div data-on-change="write" data-on-toggle="toggle" data-value="">
  <div class="lui-agent-sentence-line"><span class="lui-agent-sentence-parts"></span><span class="lui-agent-sentence-editor" tabindex="0" data-tail=""></span><span class="lui-agent-sentence-ghost"></span></div>
  <div role="listbox" hidden><span class="lui-agent-glide-mark"></span>${OPTIONS.map(
    ([value, label, after], i) => `<div role="option" id="o${i}" data-value="${value}" ${after && `data-after="${after}"`}><i></i><span><b></b>${label}</span><small></small></div>`,
  ).join("")}</div>
  <button class="lui-agent-btn">Turn on</button><span class="lui-agent-sentence-switch" hidden><div><label><input type="checkbox" checked></label></div></span>
</div>`

const sentence = (value, fn) => async () => {
  const tail = value.slice(value.lastIndexOf("}") + 1)
  const html = HTML.replace('data-value=""', `data-value="${value}"`).replace('data-tail=""></span>', `data-tail="${tail}">${tail}</span>`)
  const h = mountHook(hooks.LanternAgentAutomationSentence, html)
  const { window, el, hook } = h
  globalThis.getSelection = window.getSelection.bind(window)
  const editor = el.querySelector(".lui-agent-sentence-editor")
  const sent = []
  hook.pushEvent = (event, payload, reply) => sent.push({ event, ...payload, reply })
  const s = {
    window, el, hook, editor, sent,
    // jsdom puts the caret at the start after the focus event. A browser does not.
    focus() {
      editor.focus()
      hook.caret(editor.textContent.length)
    },
    // One letter at the caret, as the browser does it.
    type(text) {
      for (const letter of text) {
        const at = hook.at()
        editor.textContent = editor.textContent.slice(0, at) + letter + editor.textContent.slice(at)
        hook.caret(at + 1)
        editor.dispatchEvent(new window.Event("input", { bubbles: true }))
      }
    },
    key: (key, more = {}) => editor.dispatchEvent(new window.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true, ...more })),
    ghost: () => el.querySelector(".lui-agent-sentence-ghost").textContent,
    rows: () => [...el.querySelectorAll("[role=option]:not([hidden])")].map((r) => (r.getAttribute("aria-selected") === "true" ? "*" : "") + r.dataset.value),
    // The server draws a sentence.
    draw(v) {
      el.dataset.value = v
      editor.dataset.tail = v.slice(v.lastIndexOf("}") + 1)
      hook.beforeUpdate()
      hook.updated()
    },
    // The server answers the oldest edit it has not answered.
    answer(change = (v) => v) {
      const next = sent.find((e) => e.reply && !e.done)
      next.done = true
      s.draw(change(next.value))
      next.reply({})
    },
    values: () => sent.map((e) => e.value),
  }
  try {
    await fn(s)
  } finally {
    h.unmount()
  }
}

let sizes
globalThis.ResizeObserver = class {
  constructor(fn) {
    sizes = fn
  }
  observe() {}
  disconnect() {
    sizes = null
  }
}

const later = (ms) => new Promise((resolve) => setTimeout(resolve, ms))

test("offers what may follow the words before it", sentence("", (s) => {
  s.focus()
  s.type("When a")
  assert.deepEqual(s.rows(), ["*review", "order"])
  assert.equal(s.ghost(), " review comes in")
  s.type("n")
  assert.deepEqual(s.rows(), ["*order"])
  assert.ok(s.el.hasAttribute("data-found"))
  s.type("d a")
  assert.deepEqual(s.rows(), [], "'a' does not follow 'and'")
  assert.equal(s.ghost(), "")
  assert.ok(!s.el.hasAttribute("data-found"))
}))

test("a word that only ends like the one before it does not count", sentence("", (s) => {
  s.focus()
  s.type("Awhen a")
  assert.deepEqual(s.rows(), [])
}))

test("without a word before it, takes three letters or a sign", sentence("", (s) => {
  s.focus()
  s.type("post ev")
  assert.deepEqual(s.rows(), [])
  s.type("e")
  assert.deepEqual(s.rows(), ["*daily", "monday"])
  s.type("n #")
  assert.deepEqual(s.rows(), ["*ops"])
}))

test("Tab takes the option at once, and the server hears a tag", sentence("", (s) => {
  s.focus()
  s.type("When a r")
  assert.equal(s.key("Tab"), false, "the focus stays")
  assert.equal(s.editor.textContent, "When a review comes in ")
  assert.deepEqual(s.values(), ["When {review} "])
  s.answer()
  assert.equal(s.editor.textContent, " ", "the server draws the rest")
  assert.equal(s.hook.at(), 1)
  assert.equal(s.key("Tab"), true, "nothing to take: on to the next control")
}))

test("the arrows go round the options, Enter takes one", sentence("", (s) => {
  s.focus()
  s.type("When a")
  s.key("ArrowDown")
  assert.deepEqual(s.rows(), ["review", "*order"])
  assert.equal(s.ghost(), "n order ships")
  assert.equal(s.editor.getAttribute("aria-activedescendant"), "o1")
  s.key("ArrowDown")
  assert.deepEqual(s.rows(), ["*review", "order"])
  s.key("ArrowUp")
  s.key("Enter")
  assert.deepEqual(s.values(), ["When {order} "])
}))

test("Shift and Tab leaves, without taking anything", sentence("", (s) => {
  s.focus()
  s.type("When a r")
  assert.equal(s.key("Tab", { shiftKey: true }), true)
  assert.deepEqual(s.values(), [])
}))

test("Escape puts the options away until the next letter", sentence("", (s) => {
  s.focus()
  s.type("When a")
  s.key("Escape")
  assert.deepEqual(s.rows(), [])
  assert.equal(s.editor.getAttribute("aria-expanded"), "false")
  s.type(" ")
  assert.deepEqual(s.rows(), ["*review"])
}))

test("a click on an option takes it", sentence("", (s) => {
  s.focus()
  s.type("When a")
  s.el.querySelector("[data-value=order] b").click()
  assert.deepEqual(s.values(), ["When {order} "])
  assert.equal(s.window.document.activeElement, s.editor)
}))

test("the server hears the text after a pause, and braces never", sentence("", async (s) => {
  s.focus()
  s.type("Whe{n}")
  assert.deepEqual(s.values(), [])
  await later(330)
  assert.deepEqual(s.values(), ["When"])
  s.type(" it")
  s.editor.blur()
  assert.deepEqual(s.values(), ["When", "When it"], "at once when the person leaves")
}))

test("what is typed before the answer stays, also with two edits on the way", sentence("", (s) => {
  s.focus()
  s.type("When a r")
  s.key("Tab")
  s.type("mentioning mel")
  s.key("Tab")
  s.type(", se")
  assert.equal(s.editor.textContent, "When a review comes in mentioning melted, se")
  s.answer()
  assert.equal(s.editor.textContent, " mentioning melted, se")
  s.answer()
  assert.equal(s.editor.textContent, ", se")
  assert.equal(s.hook.at(), 4)
  s.key("Tab")
  assert.equal(s.values().at(-1), "When {review} mentioning {melted}, {mail} ")
}))

test("a sign after a tag takes the place of the space", sentence("When {review} ", (s) => {
  s.focus()
  s.type(",")
  assert.equal(s.editor.textContent, ",")
}))

test("Backspace after a tag takes it out", sentence("When {review}", (s) => {
  s.focus()
  s.key("Backspace")
  assert.deepEqual(s.values(), ["When "])
  s.answer()
  assert.equal(s.editor.textContent, "When ")
  assert.equal(s.key("Backspace"), true, "the browser takes a letter")
}))

test("a row in the menu of a tag changes it or takes it out", sentence("When {review} mentioning {melted}, so", (s) => {
  const pick = (tag, to) => {
    const row = s.window.document.createElement("button")
    row.dataset.tag = tag
    if (to) row.dataset.to = to
    s.el.append(row)
    row.click()
    s.answer()
  }
  pick(0, "order")
  assert.equal(s.values().at(-1), "When {order} mentioning {melted}, so")
  pick(0)
  assert.equal(s.values().at(-1), "When mentioning {melted}, so", "one space, not two")
  pick(0)
  assert.equal(s.values().at(-1), "When mentioning , so")
}))

test("follows the server, but not over what a person has typed", sentence("When", (s) => {
  s.draw("When it")
  assert.equal(s.editor.textContent, "When it")
  s.focus()
  s.type("!")
  s.draw("When it rains")
  assert.equal(s.editor.textContent, "When it!")
  s.draw("When {review}")
  assert.equal(s.editor.textContent, "When it!")
}))

test("the server has the last word on what it was sent", sentence("", (s) => {
  s.focus()
  s.type("damn")
  s.editor.blur()
  s.answer(() => "d***")
  assert.equal(s.editor.textContent, "d***")
}))

test("a caret in the middle stays there, and offers nothing", sentence("When a r", (s) => {
  s.focus()
  assert.deepEqual(s.rows(), ["*review"])
  s.hook.caret(4)
  s.hook.show()
  assert.deepEqual(s.rows(), [])
  s.draw("Then when a r")
  assert.equal(s.hook.at(), 9)
}))

test("offers without focus only while an agent writes", sentence("When a r", (s) => {
  assert.deepEqual(s.rows(), [])
  s.el.dataset.writing = ""
  s.draw("When a re")
  assert.deepEqual(s.rows(), ["*review"])
  assert.equal(s.ghost(), "view comes in")
}))

test("the switch and the button say on or off, and Enter presses the button", sentence("{review}.", (s) => {
  s.el.querySelector("[type=checkbox]").click()
  assert.equal(s.sent[0].event, "toggle")
  assert.equal(s.sent[0].enabled, false)
  s.focus()
  s.key("Enter")
  assert.equal(s.sent[1].enabled, true)
}))

test("events go to phx-target", sentence("", (s) => {
  const to = []
  s.hook.pushEventTo = (target, event, payload) => to.push([target, event, payload.value])
  s.el.setAttribute("phx-target", "#x")
  s.focus()
  s.type("Hi")
  s.editor.blur()
  assert.deepEqual(to, [["#x", "write", "Hi"]])
}))

const escape = (s) => s.key("Escape")

test("Escape is for the options only while nothing is open on top of them, and then for nobody else", sentence("", (s) => {
  const { document } = s.window
  let others = 0
  document.addEventListener("keydown", (e) => e.defaultPrevented || others++, { capture: true })
  s.focus()
  s.type("When a")
  assert.equal(globalThis.__lanternLayers.open.at(-1), s.el.querySelector("[role=listbox]"))
  const menu = document.body.appendChild(document.createElement("div"))
  globalThis.__lanternLayers.open.push(menu)
  escape(s)
  assert.deepEqual(s.rows(), ["*review", "order"], "it was for the menu")
  assert.equal(others, 1)
  menu.remove()
  escape(s)
  assert.deepEqual(s.rows(), [])
  assert.equal(others, 1, "a dialog around the sentence stays open")
  assert.deepEqual(globalThis.__lanternLayers.open.filter((el) => el.isConnected), [])
  escape(s)
  assert.equal(others, 2)
}))

test("the right arrow takes an option at the end of the text", sentence("", (s) => {
  s.focus()
  assert.equal(s.key("ArrowRight"), true, "nothing to take")
  s.type("When a r")
  assert.equal(s.key("ArrowRight"), false)
  assert.deepEqual(s.values(), ["When {review} "])
}))

test("the focus stays here when the server takes away what had it", sentence("When {review}", (s) => {
  const { document } = s.window
  const [button, on] = ["button", "span:has([type=checkbox])"].map((el) => s.el.querySelector(el))
  const patch = (fn) => {
    s.hook.beforeUpdate()
    fn()
    s.hook.updated()
  }
  const enabled = (is) => () => ([button.hidden, on.hidden] = [is, !is])
  button.focus()
  patch(enabled(true))
  assert.equal(document.activeElement.type, "checkbox")
  s.focus()
  s.key("Enter")
  assert.equal(s.sent.length, 0, "there is no button to press")
  on.querySelector("input").focus()
  patch(enabled(false))
  assert.equal(document.activeElement.className, "lui-agent-btn")
  patch(() => (button.disabled = true))
  assert.equal(document.activeElement, s.editor)

  const parts = s.el.querySelector(".lui-agent-sentence-parts")
  const tag = (to) => (parts.innerHTML = `<div class="lui-dropdown"><button class="lui-agent-sentence-tag">${to}</button><i data-tag="0" data-to="order"></i></div>`)
  tag("review")
  parts.querySelector("button").focus()
  parts.querySelector("i").click()
  patch(() => tag("order"))
  assert.equal(document.activeElement.textContent, "order", "the tag that was changed")
  patch(() => parts.replaceChildren())
  assert.equal(document.activeElement, s.editor)
}))

test("what was typed while the connection was gone is sent once it is back", sentence("When it", (s) => {
  s.focus()
  s.type(" rai")
  s.hook.flush()
  s.answer()
  s.hook.disconnected()
  s.type("ns")
  s.hook.flush()
  // The page of the server starts again.
  s.draw("When it")
  assert.equal(s.editor.textContent, "When it rains")
  s.hook.reconnected()
  assert.equal(s.values().at(-1), "When it rains")
}))

test("without an edit the server says what it is after a reconnect", sentence("When it", (s) => {
  s.hook.disconnected()
  s.draw("When it snows")
  s.hook.reconnected()
  assert.equal(s.editor.textContent, "When it snows")
  assert.deepEqual(s.sent, [])
}))

test("the highlight is measured again when the options become visible", sentence("When a", (s) => {
  s.el.dataset.writing = ""
  s.hook.show()
  const row = s.el.querySelector("[role=option]")
  Object.defineProperty(row, "offsetHeight", { value: 32 })
  assert.equal(s.el.querySelector(".lui-agent-glide-mark").style.height, "0px", "a closed dialog")
  sizes()
  assert.equal(s.el.querySelector(".lui-agent-glide-mark").style.height, "32px")
}))

test("the options and the one that is chosen stay through a patch", sentence("", (s) => {
  s.focus()
  s.type("When a")
  s.key("ArrowDown")
  s.draw("")
  assert.deepEqual(s.rows(), ["review", "*order"])
  assert.equal(s.editor.getAttribute("aria-expanded"), "true")
  assert.equal(s.editor.textContent, "When a")
}))
