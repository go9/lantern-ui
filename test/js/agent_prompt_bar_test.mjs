// The prompt bar and its model picker: what people type is never lost and never sent twice.
import assert from "node:assert/strict"
import { mock, test } from "node:test"
import { keydown, mountHook, sleep, type } from "./helpers/dom.mjs"
import hooks from "./helpers/agent.mjs"

const { LanternAgentPrompt, LanternAgentModels } = hooks

globalThis.ResizeObserver = class {
  observe() {}
  disconnect() {}
}
globalThis.CSS = { escape: (text) => text }

const option = (id, name, more = "") =>
  `<div id="${id}" role="option" data-name="${name}" ${more}>${name}</div>`

const menu = (kind, options) => `
  <div id="p-${kind}" class="lui-agent-prompt-menu" hidden>
    <div><span class="lui-agent-glide-mark"></span><div id="p-${kind}-list" role="listbox">${options}</div></div>
    <p data-part="empty" hidden>No results</p>
  </div>`

const BAR = `
  <form id="p" data-max-length="40" data-too-long="Characters too many: %{count}. The limit is %{limit}." data-paste="20" data-paste-name="Pasted text.txt" data-listening="Listening…" data-no-microphone="No microphone.">
    <p data-part="note" id="p-note" hidden></p>
    <div>
      <button type="button" data-part="plus" aria-expanded="false">+</button>
      <div class="lui-agent-prompt-box" data-value="" data-placeholder="Ask">
        <span></span><textarea name="text"></textarea><input type="hidden" name="message_id">
      </div>
      <input type="file" name="files">
      <button type="submit" disabled>Send</button>
    </div>
    ${menu("sources", option("s0", "Mail") + option("s1", "Sales data") + option("s2", "Sheets", 'data-connected="false" phx-click="connect"') + option("s3", "Files", 'data-part="attach"'))}
    ${menu("commands", option("c0", "/compare") + option("c1", "/clear", 'phx-click="clear"'))}
  </form>`

const bar = async (fn, html = BAR) => {
  const h = mountHook(LanternAgentPrompt, html)
  const before = { Event: globalThis.Event, File: globalThis.File }
  Object.assign(globalThis, { Event: h.window.Event, File: h.window.File })
  const field = h.document.querySelector("textarea")
  const send = h.document.querySelector('[type="submit"]')
  const sent = []
  const uploads = []
  let answered
  h.hook.uploadTo = (_el, name, files) => uploads.push([name, files])
  // As LiveView does: it pushes the form, and says when the answer is in the page.
  h.el.addEventListener("submit", (e) => {
    e.preventDefault()
    sent.push({ text: field.value, id: h.document.querySelector('[name="message_id"]').value })
    const answer = new Promise((resolve) => (answered = resolve))
    push(h.el, { eventType: "submit", payload: {}, loadingComplete: answer, lockComplete: answer })
  })
  const push = (target, detail) =>
    target.dispatchEvent(new h.window.CustomEvent("phx:push", { bubbles: true, detail }))
  const answer = async (patch = () => {}) => {
    patch()
    h.hook.updated()
    answered()
    await sleep(0)
  }
  const write = (text) => {
    field.focus()
    type(field, text)
    field.setSelectionRange(text.length, text.length)
    field.dispatchEvent(new h.window.Event("click", { bubbles: true }))
  }
  const open = () => [...h.document.querySelectorAll(".lui-agent-prompt-menu")].find((m) => !m.hidden)
  const shown = () => [...(open()?.querySelectorAll('[role="option"]') ?? [])].filter((o) => !o.hidden).map((o) => o.dataset.name)
  try {
    await fn({ ...h, field, send, sent, uploads, push, answer, write, open, shown })
  } finally {
    h.unmount()
    Object.assign(globalThis, before)
  }
}

test("Enter sends, Shift+Enter and an input method do not", () =>
  bar(({ field, send, sent, write }) => {
    assert.equal(send.disabled, true)
    write("   ")
    keydown(field, "Enter")
    assert.equal(sent.length, 0, "spaces are not a message")

    write("Hello")
    assert.equal(send.disabled, false)
    assert.equal(keydown(field, "Enter", { shiftKey: true }).defaultPrevented, false)
    keydown(field, "Enter", { isComposing: true })
    keydown(field, "Enter", { keyCode: 229 })
    assert.equal(sent.length, 0)
    assert.equal(keydown(field, "Enter").defaultPrevented, true)
    assert.equal(sent[0].text, "Hello")
  }))

test("a message goes once, and what is typed meanwhile is the next one", () =>
  bar(async ({ field, send, sent, write, answer }) => {
    write("One")
    keydown(field, "Enter")
    assert.equal(send.disabled, true)
    keydown(field, "Enter")
    assert.equal(sent.length, 1)
    write("One and two")
    await answer()
    assert.equal(field.value, " and two")
    assert.equal(send.disabled, false)

    write("One")
    keydown(field, "Enter")
    await answer()
    assert.equal(field.value, "")
    assert.equal(send.disabled, true)
    assert.notEqual(sent[1].id, sent[0].id, "the same words later are a new message")
  }))

test("a refused message stays, and keeps its id for the next try", () =>
  bar(async ({ el, field, sent, write, answer }) => {
    write("Hello")
    keydown(field, "Enter")
    await answer(() => el.setAttribute("data-error", ""))
    assert.equal(field.value, "Hello")
    keydown(field, "Enter")
    assert.equal(sent[1].id, sent[0].id)
    await answer(() => el.removeAttribute("data-error"))
    assert.equal(field.value, "")
  }))

test("after a lost connection the text can be sent again", () =>
  bar(({ hook, field, send, sent, write }) => {
    write("Hello")
    keydown(field, "Enter")
    hook.disconnected()
    hook.reconnected()
    assert.equal(send.disabled, false)
    keydown(field, "Enter")
    assert.equal(sent[1].id, sent[0].id)
  }))

test("LiveView hears of the next message when the last one has its answer", () =>
  bar(async ({ window, field, write, answer }) => {
    const heard = []
    window.addEventListener("input", () => heard.push(field.value))
    write("One")
    keydown(field, "Enter")
    write("One, two")
    assert.deepEqual(heard, ["One"])
    await answer()
    assert.deepEqual(heard, ["One", ", two"])
  }))

test("an error that a later change of the form keeps back still keeps the text", () =>
  bar(async ({ el, field, write, push, answer }) => {
    write("One")
    keydown(field, "Enter")
    let unlock
    push(el, { eventType: "change", lockComplete: new Promise((resolve) => (unlock = resolve)) })
    await answer()
    assert.equal(field.value, "One")
    el.dataset.error = ""
    unlock()
    await sleep(0)
    assert.equal(field.value, "One")
  }))

test("a send that LiveView gives up, since a file failed, keeps the text", () =>
  bar(async ({ window, el, field, send, write, push }) => {
    const message = async (read) => {
      let answered
      const answer = new Promise((resolve) => (answered = resolve))
      push(el, { eventType: "submit", loadingComplete: answer, lockComplete: answer })
      write(`${field.value} and two`)
      const formData = new window.FormData()
      formData.set("text", field.value)
      if (read) el.dispatchEvent(Object.assign(new window.Event("formdata"), { formData }))
      answered()
      await sleep(0)
      return formData.get("text")
    }
    write("One")
    await message(false)
    assert.equal(field.value, "One and two")
    assert.equal(send.disabled, false)
    assert.equal(await message(true), "One and two", "what is typed after Send does not go along")
    assert.equal(field.value, " and two")
  }))

test("files that went are not sent again, and a new one waits until the server has it", () =>
  bar(async ({ hook, el, document, field, send, sent, write, push, answer }) => {
    el.insertAdjacentHTML("afterbegin", '<div id="f0" data-part="file">a.txt</div>')
    hook.updated()
    keydown(field, "Enter")
    await answer()
    assert.equal(send.disabled, true, "it is still on the page")
    write("Next")
    assert.equal(send.disabled, false)

    let unlock
    const lockComplete = new Promise((resolve) => (unlock = resolve))
    push(document.querySelector('[type="file"]'), { eventType: "change", lockComplete })
    push(el, { eventType: "change", lockComplete })
    keydown(field, "Enter")
    assert.equal(sent.length, 1)
    unlock()
    await sleep(0)
    keydown(field, "Enter")
    assert.equal(sent.length, 2)
  }))

test("a file over the limit goes up when there is room again", () =>
  bar(({ hook, el, document }) => {
    let told = 0
    document.querySelector('[type="file"]').addEventListener("input", () => told++)
    el.dataset.full = ""
    hook.updated()
    assert.equal(told, 0)
    delete el.dataset.full
    hook.updated()
    hook.updated()
    assert.equal(told, 1)
  }))

test("no value, the same value and a new connection keep a draft", () =>
  bar(({ hook, field, write, document }) => {
    const box = document.querySelector(".lui-agent-prompt-box")
    const give = (value) => {
      if (value === undefined) delete box.dataset.value
      else box.dataset.value = value
      hook.updated()
      return field.value
    }
    write("Mine")
    field.blur()
    assert.equal(give(undefined), "Mine")
    assert.equal(give("Idea"), "Idea")
    write("Idea!")
    field.blur()
    assert.equal(give("Idea"), "Idea!")
    assert.equal(give(undefined), "Idea!")
    hook.disconnected()
    assert.equal(give("Start"), "Idea!")
    hook.reconnected()
    assert.equal(give("Start"), "Idea!")
    assert.equal(give("Idea"), "Idea", "after another one it is new again")
    assert.equal(give(""), "")
  }))

test("Enter does not send when the source under it goes away", () =>
  bar(({ hook, field, sent, write, document }) => {
    write("@mail")
    document.querySelector("#s0").remove()
    hook.updated()
    keydown(field, "Enter")
    assert.equal(sent.length, 0)
    write("@mail!")
    keydown(field, "Enter")
    assert.equal(sent.length, 1, "this is only text")
  }))

test("a patch changes the text only when nobody is typing", () =>
  bar(({ hook, field, write, document }) => {
    const box = document.querySelector(".lui-agent-prompt-box")
    write("Mine")
    box.dataset.value = "From the server"
    hook.updated()
    assert.equal(field.value, "Mine")
    field.blur()
    hook.updated()
    assert.equal(field.value, "Mine", "an old value is not news")
    box.dataset.value = "Newer"
    box.dataset.placeholder = "Reply"
    hook.updated()
    assert.equal(field.value, "Newer")
    assert.equal(field.placeholder, "Reply")
  }))

test("text over the limit says so and is not sent", () =>
  bar(({ field, send, sent, write, document }) => {
    const note = document.querySelector("#p-note")
    write("x".repeat(43))
    assert.match(note.textContent, /^Characters too many: 3\. The limit is 40\.$/)
    assert.equal(note.hidden, false)
    assert.equal(field.hasAttribute("aria-invalid"), true)
    assert.equal(send.disabled, true)
    keydown(field, "Enter")
    assert.equal(sent.length, 0)
    write("x")
    assert.equal(note.hidden, true)
  }))

test("a hold, a broken file and a file alone decide if it can be sent", () =>
  bar(({ hook, el, send, write }) => {
    write("Hello")
    el.dataset.hold = ""
    hook.updated()
    assert.equal(send.disabled, true)
    delete el.dataset.hold
    write("")
    el.insertAdjacentHTML("afterbegin", '<div data-part="file">a.txt</div>')
    hook.updated()
    assert.equal(send.disabled, false, "a file needs no words")
    el.firstElementChild.dataset.error = ""
    hook.updated()
    assert.equal(send.disabled, true)
  }))

test("a small bar shows its tools while it is used, and is small again after a press elsewhere", () => {
  const html = BAR.replace('<form id="p"', '<form id="p" data-size="sm"').replace(
    '<input type="file"',
    '<div class="lui-agent-prompt-tools" data-folded><button type="button" id="model">Model</button></div><input type="file"',
  )
  return bar(async ({ field, hook, document, write }) => {
    const tools = document.querySelector(".lui-agent-prompt-tools")
    const folded = () => tools.hasAttribute("data-folded")
    let pressed = null // jsdom says that the body is `:active`
    const find = document.querySelector.bind(document)
    document.querySelector = (selector) => (selector === ":active" ? pressed : find(selector))
    assert.equal(folded(), true)
    field.focus()
    assert.equal(folded(), false)
    document.querySelector("#model").focus()
    await sleep(250)
    assert.equal(folded(), false)

    // What is pressed must not move away under the finger.
    pressed = document.body
    document.querySelector("#model").blur()
    await sleep(250)
    assert.equal(folded(), false)
    pressed = null
    await sleep(250)
    assert.equal(folded(), true)

    // Safari: the button that is pressed does not get the focus.
    const press = (el) => el.dispatchEvent(new document.defaultView.Event("pointerdown", { bubbles: true }))
    field.focus()
    press(document.querySelector("#model"))
    field.blur()
    await sleep(250)
    assert.equal(folded(), false)
    press(document.body)
    await sleep(250)
    assert.equal(folded(), true)

    write("Hello")
    field.blur()
    await sleep(250)
    assert.equal(folded(), false)
    field.value = ""
    hook.updated()
    assert.equal(folded(), true)
  }, html)
})

test("the other ways to send wait with Send, also for Lantern's menu", () =>
  bar(({ el, hook, write, document }) => {
    // The menu has read `disabled` when the page came, and wrote down what it saw.
    el.insertAdjacentHTML("beforeend", '<button type="submit" role="menuitem" id="queue" disabled data-disabled=""></button>')
    const queue = document.querySelector("#queue")
    const waits = () => [queue.disabled, queue.hasAttribute("data-disabled")]
    hook.updated()
    assert.deepEqual(waits(), [true, true])
    write("Hello")
    assert.deepEqual(waits(), [false, false])
    write("")
    assert.deepEqual(waits(), [true, true])
  }))

test("@ and / open a menu that filters, and Enter or Tab takes a row", () =>
  bar(({ field, sent, write, open, shown }) => {
    write("Look at @")
    assert.deepEqual(shown(), ["Mail", "Sales data", "Sheets", "Files"])
    assert.equal(field.getAttribute("aria-controls"), "p-sources-list")
    assert.equal(field.getAttribute("aria-activedescendant"), "s0")
    keydown(field, "ArrowDown")
    assert.equal(field.getAttribute("aria-activedescendant"), "s1")
    keydown(field, "Enter")
    assert.equal(field.value, "Look at @Sales data ")
    assert.equal(open(), undefined)
    assert.equal(field.hasAttribute("aria-controls"), false)
    assert.equal(sent.length, 0)

    write("/com")
    assert.deepEqual(shown(), ["/compare"])
    keydown(field, "Tab")
    assert.equal(field.value, "/compare ")

    write("/cl")
    keydown(field, "Enter")
    assert.equal(field.value, "", "a command that runs leaves no word")
    write("me@mail")
    assert.equal(open(), undefined, "an address is not a source")
  }))

test("no match says so, and Escape closes the menu until the next letter", () =>
  bar(({ field, write, open, shown }) => {
    write("@zz")
    assert.deepEqual(shown(), [])
    assert.equal(open().querySelector('[data-part="empty"]').hidden, false)
    write("@m")
    assert.equal(keydown(field, "Escape").defaultPrevented, true)
    assert.equal(open(), undefined)
    assert.equal(field.value, "@m")
    field.dispatchEvent(new window.Event("keyup"))
    assert.equal(open(), undefined)
    write("@ma")
    assert.deepEqual(shown(), ["Mail"])
  }))

test("a patch keeps the menu, its filter and the row", () =>
  bar(({ hook, field, write, open, shown }) => {
    write("@s")
    keydown(field, "ArrowDown")
    open().querySelectorAll('[role="option"]').forEach((o) => (o.hidden = false))
    hook.updated()
    assert.deepEqual(shown(), ["Sales data", "Sheets", "Files"])
    assert.equal(field.getAttribute("aria-activedescendant"), "s2")
  }))

test("a row that comes in front does not move the choice", () =>
  bar(({ hook, field, write, open }) => {
    write("@s")
    keydown(field, "ArrowDown")
    // The ids go by place, so LiveView gives the old ones to other rows.
    open().querySelector('[role="listbox"]').innerHTML = ["New", "Mail", "Sales data", "Sheets"].map((name, i) => option(`s${i}`, name)).join("")
    hook.updated()
    assert.equal(field.getAttribute("aria-activedescendant"), "s3", "still Sheets")
  }))

test("the plus button says what is open, also after a patch", () =>
  bar(({ hook, field, write, document }) => {
    const plus = document.querySelector('[data-part="plus"]')
    const said = () => plus.getAttribute("aria-expanded")
    write("@")
    assert.equal(said(), "true")
    plus.setAttribute("aria-expanded", "false") // as the server renders it
    hook.updated()
    assert.equal(said(), "true")
    write("/c")
    assert.equal(said(), "false", "these are the commands")
    keydown(field, "Escape")
    assert.equal(said(), "false")
    plus.removeAttribute("aria-expanded") // it only picks files
    write("/")
    assert.equal(said(), null)
  }))

test("the focus goes to the field when what had it is gone, and comes back to it after a disabled moment", () =>
  bar(({ hook, el, field, document }) => {
    const box = document.querySelector(".lui-agent-prompt-box")
    const patch = (change) => {
      hook.beforeUpdate()
      change()
      hook.updated()
    }
    el.insertAdjacentHTML("beforeend", '<button type="button" id="stop"></button>')
    const stop = document.querySelector("#stop")
    stop.focus()
    patch(() => {})
    assert.equal(document.activeElement, stop)
    patch(() => stop.remove())
    assert.equal(document.activeElement, field)

    patch(() => (box.dataset.disabled = ""))
    field.blur() // jsdom leaves the focus on a disabled field, browsers do not
    patch(() => {})
    patch(() => delete box.dataset.disabled)
    assert.equal(document.activeElement, field)

    field.blur()
    patch(() => {})
    assert.equal(document.activeElement, document.body, "it was not here")
  }))

test("pressing a button of the bar leaves the focus where it is", () =>
  bar(({ window, el, document }) => {
    el.insertAdjacentHTML("beforeend", '<button type="button" data-part="stop"></button><span data-part="file"><button type="button"></button></span><button type="button" id="mine"></button>')
    const press = (sel) => !document.querySelector(sel).dispatchEvent(new window.MouseEvent("mousedown", { bubbles: true, cancelable: true }))
    for (const sel of ['[data-part="plus"]', '[type="submit"]', '[data-part="stop"]', '[data-part="file"] button']) assert.equal(press(sel), true, sel)
    assert.equal(press("#mine"), false)
  }))

test("a source that is not connected yet leaves the menu open", () =>
  bar(({ write, open, document }) => {
    write("@")
    document.querySelector("#s2").click()
    assert.notEqual(open(), undefined)
  }))

test("the plus button shows all sources and keeps the text, then closes", () =>
  bar(({ field, write, open, shown, document }) => {
    const plus = document.querySelector('[data-part="plus"]')
    write("Hello ")
    plus.click()
    assert.equal(shown().length, 4)
    assert.equal(plus.getAttribute("aria-expanded"), "true")
    plus.click()
    assert.equal(open(), undefined)
    assert.equal(plus.getAttribute("aria-expanded"), "false")
    plus.click()
    keydown(field, "Enter")
    assert.equal(field.value, "Hello @Mail ")
    plus.click()
    document.body.insertAdjacentHTML("beforeend", '<button id="other"></button>')
    document.querySelector("#other").focus()
    assert.equal(open(), undefined, "the focus went elsewhere")
  }))

test("files and long texts that are pasted become files", () =>
  bar(({ window, field, uploads }) => {
    const paste = (text, files = [], html = "") => {
      const e = new window.Event("paste", { bubbles: true, cancelable: true })
      e.clipboardData = { files, getData: (kind) => (kind === "text/html" ? html : text) }
      field.dispatchEvent(e)
      return e.defaultPrevented
    }
    const picture = new window.File(["x"], "a.png")
    assert.equal(paste("short"), false)
    assert.equal(paste("1\t2", [picture], "<table>"), false, "cells are text")
    assert.equal(uploads.length, 0)
    assert.equal(paste("", [picture]), true)
    assert.equal(uploads[0][1][0], picture)
    assert.equal(paste("a long text, longer than twenty"), true)
    assert.equal(uploads[1][0], "files")
    assert.equal(uploads[1][1][0].name, "Pasted text.txt")
  }))

test("dictation writes after the text, and typing ends it", () => {
  let speech
  const Speech = class {
    constructor() {
      speech = this
    }
    start() {}
    stop() {
      this.onend()
    }
    abort() {
      this.aborted = true
      this.onend()
    }
  }
  return bar(({ hook, field, write, document }) => {
    const button = document.querySelector('[data-part="dictate"]')
    assert.equal(button.hidden, true, "this browser cannot listen")
    hook.Speech = Speech
    write("Hello")
    button.click()
    assert.equal(button.getAttribute("aria-pressed"), "true")
    assert.equal(field.placeholder, "Listening…")
    speech.onresult({ results: [[{ transcript: "big " }], [{ transcript: "world" }]] })
    assert.equal(field.value, "Hello big world")
    write("Hello big worlds")
    assert.equal(speech.aborted, true)
    assert.equal(field.value, "Hello big worlds")
    assert.equal(button.getAttribute("aria-pressed"), "false")
    button.click()
    speech.onerror({ error: "not-allowed" })
    speech.onend()
    assert.match(document.querySelector("#p-note").textContent, /microphone/)
  }, BAR.replace('<input type="file"', '<button type="button" data-part="dictate"></button><input type="file"'))
})

test("the rainbow runs once, and not for people who want calm", () =>
  bar(({ window, el }) => {
    el.animate = mock.fn()
    const sweep = () => el.dispatchEvent(new window.Event("lantern:agent:sweep"))
    sweep()
    assert.equal(el.animate.mock.callCount(), 1)
    window.matchMedia = () => ({ matches: true })
    sweep()
    assert.equal(el.animate.mock.callCount(), 1)
  }))

const model = (id, name, group, more = "") =>
  `<div id="${id}" role="option" data-group="${group}" aria-selected="false" ${more}><b>${name}</b></div>`
const PICKER = `
  <div data-part="content" hidden><div id="models" data-value="b">
    <input type="text">
    <div phx-update="ignore"><input type="radio" name="g" value="One" checked><input type="radio" name="g" value="Two"></div>
    <span class="lui-agent-glide-mark"></span>
    <div role="listbox">${model("m0", "Alpha", "One")}${model("m1", "Beta", "One").replace("false", "true")}${model("m2", "Alto", "Two")}</div>
    <p data-part="empty" hidden></p>
    <input type="radio" name="level" value="Low" checked>
  </div></div>`
const picker = (html = PICKER) => mountHook(LanternAgentModels, html, { rootId: "models" })

test("the model picker filters by tab and text, and starts at the model in use", () => {
  const h = picker()
  const [search] = h.el.querySelectorAll("input")
  const [, two] = h.el.querySelectorAll('[name="g"]')
  const shown = () => [...h.el.querySelectorAll('[role="option"]')].filter((o) => !o.hidden).map((o) => o.id)
  assert.deepEqual(shown(), ["m0", "m1"])
  search.focus()
  assert.equal(search.getAttribute("aria-activedescendant"), "m1")
  type(search, "al")
  assert.deepEqual(shown(), ["m0"])
  assert.equal(search.getAttribute("aria-activedescendant"), "m0")

  two.checked = true
  two.dispatchEvent(new h.window.Event("input", { bubbles: true }))
  assert.deepEqual(shown(), ["m2"])
  h.el.querySelectorAll('[role="option"]').forEach((o) => (o.hidden = false))
  h.hook.updated()
  assert.deepEqual(shown(), ["m2"], "a patch keeps the filter")
  assert.equal(search.getAttribute("aria-activedescendant"), "m2")

  let closed = 0
  h.el.addEventListener("lantern:popover:set-open", ({ detail }) => (closed += detail.open === false))
  keydown(search, "Enter")
  assert.equal(closed, 1)
  type(search, "nothing")
  assert.equal(keydown(search, "Enter").defaultPrevented, true, "Enter never sends the prompt from here")
  assert.equal(h.el.querySelector('[data-part="empty"]').hidden, false)
  h.unmount()
})

test("the model in use is in view as the panel opens, before any focus", async () => {
  const h = picker()
  const [search] = h.el.querySelectorAll("input")
  const at = () => search.getAttribute("aria-activedescendant")
  const seen = []
  h.window.HTMLElement.prototype.scrollIntoView = function () { seen.push(this.id) }
  const panel = h.el.parentElement
  const patched = () => new Promise((resolve) => setTimeout(resolve))

  assert.equal(at(), null)
  panel.hidden = false
  await patched()
  assert.deepEqual([at(), seen], ["m1", ["m1"]])

  keydown(search, "ArrowUp")
  panel.hidden = true // LiveView writes what the server knows, and the popover puts it right
  panel.hidden = false
  await patched()
  assert.equal(at(), "m0", "a patch does not move the highlight")

  panel.hidden = true
  await patched()
  panel.hidden = false
  await patched()
  assert.equal(at(), "m1", "it starts there each time")
  h.unmount()
})

test("without a search field the list has the focus, and every key", () => {
  const h = picker(PICKER.replace('<input type="text">', "").replace('role="listbox"', 'role="listbox" tabindex="0"').replace("checked", ""))
  const list = h.el.querySelector('[role="listbox"]')
  const at = () => list.getAttribute("aria-activedescendant")
  const taken = []
  h.el.addEventListener("click", ({ target }) => taken.push(target.id))
  list.focus()
  assert.equal(at(), "m1", "the model in use")
  keydown(list, "ArrowDown")
  assert.equal(at(), "m2")
  keydown(list, "ArrowDown")
  assert.equal(at(), "m0")
  keydown(list, "ArrowUp")
  assert.equal(at(), "m2")
  assert.equal(keydown(list, " ").defaultPrevented, true)
  assert.equal(keydown(list, "Enter").defaultPrevented, true)
  assert.deepEqual(taken, ["m2", "m2"])
  for (const key of ["Tab", "Escape", "a"]) assert.equal(keydown(list, key).defaultPrevented, false, key)
  h.unmount()
})

test("the rainbow runs when a flagship is chosen, not on every patch", () => {
  const h = picker()
  let sweeps = 0
  h.el.addEventListener("lantern:agent:sweep", () => sweeps++)
  h.el.dataset.flagship = ""
  h.hook.updated()
  assert.equal(sweeps, 0, "the same model")
  h.el.dataset.value = "a"
  h.hook.updated()
  h.hook.updated()
  assert.equal(sweeps, 1)
  h.el.dataset.value = "b"
  delete h.el.dataset.flagship
  h.hook.updated()
  assert.equal(sweeps, 1)
  h.unmount()
})

test("a draft is kept for each chat, and goes when the message is taken", async () => {
  const kept = new Map()
  const storage = { getItem: (key) => kept.get(key) ?? null, setItem: (key, value) => kept.set(key, value) }
  kept.set("lantern:persist:draft:chat-1", "Half a thought")
  const html = BAR.replace('data-value=""', 'data-value="" data-draft="chat-1"')
  await bar(async ({ window, hook, document, field, sent, write, answer }) => {
    Object.defineProperty(window, "localStorage", { value: storage, configurable: true })
    const box = document.querySelector(".lui-agent-prompt-box")
    const open = (draft) => { box.dataset.draft = draft; hook.updated() }
    open("chat-2")
    assert.equal(field.value, "", "the other chat has none")
    open("chat-1")
    assert.equal(field.value, "Half a thought")

    keydown(field, "Enter")
    await answer(() => hook.el.setAttribute("data-error", ""))
    assert.equal(kept.get("lantern:persist:draft:chat-1"), "Half a thought", "refused: it stays")
    hook.el.removeAttribute("data-error")

    write("Half a thought")
    keydown(field, "Enter")
    // Taking the first message can open the chat it made.
    kept.set("lantern:persist:draft:chat-3", "Another")
    await answer(() => (box.dataset.draft = "chat-3"))
    assert.equal(sent.length, 2)
    assert.equal(field.value, "Another")
    assert.equal(kept.get("lantern:persist:draft:chat-1"), "")
    assert.equal(kept.get("lantern:persist:draft:chat-3"), "Another")
  }, html)
})
