// Copying, typing, editing and selecting in LanternUI.Agent, on a clock the test moves.
import assert from "node:assert/strict"
import { afterEach, beforeEach, test } from "node:test"
import { keydown, mountHook, type } from "./helpers/dom.mjs"

// What selection_actions looks for when it loads.
const marks = new Set()
globalThis.CSS = { highlights: new Map() }
globalThis.Highlight = class {
  add(range) { marks.add(range.toString()) }
  delete() { marks.clear() }
}
const { default: hooks } = await import("./helpers/agent.mjs")
const layers = await import("../../assets/js/layer.js?again") // another copy, as in the main bundle

// A clock of our own: the mock timers of Node 26 lose timers after a clearTimeout.
const timers = new Map()
const real = { setTimeout, clearTimeout, setInterval, clearInterval }
let now = 0
let last = 0
const add = (again) => (fn, ms = 0) => (timers.set(++last, { fn, ms, at: now + ms, again }), last)
const remove = (id) => void timers.delete(id)
beforeEach(() => {
  timers.clear()
  marks.clear()
  Object.assign(globalThis, { setTimeout: add(false), clearTimeout: remove, setInterval: add(true), clearInterval: remove })
})
afterEach(() => Object.assign(globalThis, real))
const pass = (ms) => {
  for (const end = now + ms; now <= end; now++)
    for (const [id, timer] of timers) {
      if (timer.at > now) continue
      if (timer.again) timer.at = now + timer.ms
      else timers.delete(id)
      timer.fn()
    }
  now--
}
const settled = () => new Promise((resolve) => setImmediate(resolve))
const calm = (h) => (h.window.matchMedia = () => ({ matches: true }))

// ---- LanternAgentCopy

const copy = (html, clipboard) => {
  const h = mountHook(hooks.LanternAgentCopy, html)
  Object.defineProperty(globalThis, "navigator", { configurable: true, value: { clipboard } })
  const status = h.document.getElementById("c-status")
  const click = async () => {
    h.el.click()
    await settled()
  }
  return { ...h, status, click }
}

test("copies the given text or the element, and says so for a moment", async () => {
  const written = []
  const clipboard = { writeText: async (text) => void written.push(text) }
  const h = copy(`<button id="c" data-from="p" data-copied-text="Copied"></button><span id="c-status"></span><pre id="p">a\nb</pre>`, clipboard)
  try {
    await h.click()
    h.document.getElementById("p").dataset.luiCopy = "**a**"
    await h.click()
    assert.deepEqual(written, ["a\nb", "**a**"])
    assert.ok(h.el.hasAttribute("data-copied"))
    assert.equal(h.status.textContent, "Copied")
    pass(1000)
    await h.click() // again: the check stays its full time
    pass(1000)
    assert.ok(h.el.hasAttribute("data-copied"))
    pass(500)
    assert.ok(!h.el.hasAttribute("data-copied"))
    assert.equal(h.status.textContent, "")
  } finally {
    h.unmount()
  }
})

test("says that it could not copy when the browser refuses", async () => {
  const h = copy(`<button id="c" data-from="c" data-copied-text="Copied" data-failed-text="Could not copy"></button><span id="c-status"></span>`, { writeText: () => Promise.reject() })
  await h.click()
  assert.equal(h.status.textContent, "Could not copy")
  assert.ok(!h.el.hasAttribute("data-copied"))
  h.unmount()
})

// ---- LanternAgentWidth

test("a button glides from its old width to its new one, unless motion is off", () => {
  const h = mountHook({ mounted() {}, ...hooks.LanternAgentWidth }, `<span><button>Accept</button></span>`)
  const runs = []
  let width = 60
  Object.defineProperty(h.el.firstElementChild, "offsetWidth", { get: () => width })
  h.el.firstElementChild.animate = (frames, { duration }) => runs.push([...frames.map((frame) => frame.width), duration])
  const patch = (to) => {
    h.hook.beforeUpdate()
    width = to
    h.hook.updated()
  }
  patch(60)
  patch(90)
  calm(h)
  patch(60)
  assert.deepEqual(runs, [["60px", "90px", 200]])
  h.unmount()
})

// ---- LanternAgentAnswer

// Patches as LiveView does: equal elements stay, and a text node gets a new `nodeValue`.
const ignored = new WeakMap()
const morph = (from, to) => {
  for (const { name } of [...from.attributes]) if (!to.hasAttribute(name) && ignored.get(from) !== name) from.removeAttribute(name)
  for (const { name, value } of to.attributes) from.setAttribute(name, value)
  const [old, next] = [[...from.childNodes], [...to.childNodes]]
  next.forEach((node, i) => {
    if (old[i]?.nodeName !== node.nodeName) old[i] ? old[i].replaceWith(node) : from.append(node)
    else if (node.nodeType === 1) morph(old[i], node)
    else if (old[i].nodeValue !== node.nodeValue) old[i].nodeValue = node.nodeValue
  })
  old.slice(next.length).forEach((node) => node.remove())
}

const answer = (html, streaming = true) => {
  const h = mountHook(
    { ...hooks.LanternAgentAnswer, js: () => ({ ignoreAttributes: (el, name) => ignored.set(el, name) }) },
    `<div ${streaming ? "data-streaming" : ""}><div>${html}</div><span role="status" data-ready="The answer is ready"></span></div>`,
  )
  const [body, status] = h.el.children
  const patch = (next, streaming = true) => {
    h.hook.beforeUpdate()
    assert.equal(body.querySelector(".lui-agent-answer-caret"), null, "the patch must not meet the caret")
    const to = h.document.createElement("div")
    to.innerHTML = next
    morph(body, to)
    h.el.toggleAttribute("data-streaming", streaming)
    h.hook.updated()
  }
  const seen = () => {
    const visible = body.cloneNode(true)
    visible.querySelectorAll("[data-ahead]").forEach((el) => el.remove())
    return visible.textContent
  }
  return { ...h, body, status, patch, seen, caret: () => body.querySelector(".lui-agent-answer-caret") }
}

test("the Tab key gets to code that is wider than the answer, and only to that", () => {
  const h = answer("<pre>long</pre><pre class='own'>long</pre>", false)
  const [code, own] = h.body.children
  assert.equal(code.hasAttribute("tabindex"), false)
  for (const el of [code, own]) Object.defineProperty(el, "scrollWidth", { value: 500 })
  h.patch("<pre>long!</pre><pre class='own'>long</pre>", false)
  h.patch("<pre>longer</pre><pre class='own'>long</pre>", false)
  assert.equal(code.getAttribute("tabindex"), "0", "it stays after a patch")
  assert.equal(own.hasAttribute("tabindex"), false)
  h.unmount()
})

test("types what arrives word by word, inside the server's elements", () => {
  const h = answer("<p></p>")
  assert.ok(h.caret())
  h.patch("<p>One <b>two</b> three</p><p>four</p>")
  assert.equal(h.seen(), "One")
  assert.ok(h.el.hasAttribute("data-typing"))
  assert.ok(h.body.lastElementChild.hasAttribute("data-ahead"))
  pass(55)
  assert.equal(h.seen(), "One two")
  assert.equal(h.caret().parentElement.tagName, "B")
  h.patch("<p>One <b>two</b> three</p><p>four five</p>")
  assert.equal(h.seen(), "One two", "a patch must not start it again or show more")
  pass(55)
  assert.equal(h.seen(), "One two threefour")
  assert.equal(h.status.textContent, "")
  h.patch("<p>One <b>two</b> three</p><p>four five</p>", false)
  pass(55)
  assert.equal(h.seen(), "One two threefour five")
  assert.ok(!h.el.hasAttribute("data-typing"))
  assert.equal(h.caret(), null)
  assert.equal(h.status.textContent, "The answer is ready")
  h.unmount()
})

test("an answer types around chart and diagram hooks without touching their live contents", () => {
  const h = answer("<p>Start</p>")
  const visuals = `<div phx-hook="ChartInteraction"><svg><text>Orders per day</text></svg></div>` +
    `<table><tr><td>First row</td></tr></table>` +
    `<div phx-hook="LanternDiagram"><pre>flowchart LR\nA --> B</pre></div>`
  h.patch(`<p>Start with this</p>${visuals}<pre>more code here</pre>`)
  assert.ok(h.el.hasAttribute("data-typing"))
  const [chart, diagram] = h.body.querySelectorAll("[phx-hook]")
  assert.equal(diagram.textContent, "flowchart LR\nA --> B")
  chart.append("tooltip")
  diagram.append("picture")
  pass(1000)
  assert.equal(chart.textContent, "Orders per daytooltip")
  assert.equal(diagram.textContent, "flowchart LR\nA --> Bpicture")
  assert.equal(h.body.querySelector("[phx-hook] [data-ahead]"), null)
  assert.ok(h.seen().endsWith("more code here"))
  h.unmount()
})

test("the caret waits behind the last word while more may come", () => {
  const h = answer("<p>One</p>")
  h.patch("<p>One two</p>")
  pass(55)
  assert.ok(!h.el.hasAttribute("data-typing"))
  assert.equal(h.caret().previousSibling.data, "One two")
  h.patch("<p>One two</p>", false)
  assert.equal(h.caret(), null)
  assert.equal(h.status.textContent, "The answer is ready")
  h.unmount()
})

test("the caret sits behind a citation, not in it", () => {
  const h = answer(`<p>One <a class="lui-agent-citation">site</a></p>`)
  assert.equal(h.caret().previousElementSibling.tagName, "A")
  h.unmount()
})

test("what a person selected or opened stays while the text grows", () => {
  const h = answer("<p>One <b>two</b></p>")
  h.patch("<p>One <b>two</b> three four five</p><details><summary>More</summary>six</details>")
  const range = h.document.createRange() // the browser's selection is such a live range
  const tail = h.body.firstElementChild.childNodes[2]
  range.setStart(tail, 1)
  range.setEnd(tail, 6)
  const same = (when) => assert.equal(range.toString(), "three", when)
  pass(55)
  same("typing")
  h.patch("<p>One <b>two</b> three four five!</p><details><summary>More</summary>six</details>")
  same("a patch")
  pass(550)
  assert.equal(h.seen(), "One two three four five!Moresix")
  h.body.querySelector("details").setAttribute("open", "")
  h.patch("<p>One <b>two</b> three four 5!</p><details><summary>More</summary>six seven</details>")
  same("a correction further on")
  h.patch("<p>One <b>two</b> three four 5!</p><details><summary>More</summary>six seven</details>", false)
  pass(550)
  same("the end")
  assert.equal(h.body.firstElementChild.childNodes[2], tail)
  assert.ok(h.body.querySelector("details").hasAttribute("open"))
  h.unmount()
})

test("what is on the page is not held back again when a text above it grows", () => {
  const h = answer("<p>One</p><p>last 1</p>")
  h.patch("<p>One two three</p><p>last 2</p><p>new</p>")
  assert.equal(h.seen(), "One two threelast ")
  pass(110)
  assert.equal(h.seen(), "One two threelast 2new")
  h.unmount()
})

test("the button that asked again has the focus when the new answer is there", () => {
  const h = answer("<p>One</p>", false)
  const button = h.document.createElement("button")
  h.el.append(button)
  button.focus()
  h.patch("<p></p>")
  button.blur() // hidden while the answer comes
  h.patch("<p>Two</p>", false)
  pass(55)
  assert.equal(h.document.activeElement, button)
  h.unmount()
})

test("a follow-up that is taken away leaves its focus to the transcript, and to nothing else", () => {
  const h = answer("<p>Yes</p>", false)
  const transcript = h.document.createElement("div")
  transcript.tabIndex = 0
  h.el.before(transcript)
  transcript.append(h.el)
  const ask = () => {
    h.el.insertAdjacentHTML("beforeend", `<div class="lui-agent-answer-next"><button>Why?</button></div>`)
    h.el.querySelector("button").focus()
  }
  const other = transcript.parentElement.appendChild(h.document.createElement("button"))

  ask()
  h.patch("<p>Yes</p>", false)
  assert.equal(h.document.activeElement.textContent, "Why?", "it is still there")
  h.el.lastElementChild.remove()
  h.patch("<p>Yes</p>", false)
  assert.equal(h.document.activeElement, transcript)

  ask()
  other.focus()
  h.el.lastElementChild.remove()
  h.patch("<p>Yes</p>", false)
  assert.equal(h.document.activeElement, other)
})

test("goes faster when a lot waits", () => {
  const h = answer("<p></p>")
  h.patch(`<p>${"word ".repeat(100)}</p>`)
  assert.equal(h.seen().trim().split(" ").length, 6)
  h.unmount()
})

test("another answer starts again, a corrected word does not", () => {
  const h = answer("<p>One two three four</p>")
  h.patch("<p>One two three fours five</p>")
  assert.match(h.seen(), /^One two three four/)
  h.patch("<p>Something else</p>")
  assert.equal(h.seen(), "")
  pass(55)
  assert.equal(h.seen(), "Something")
  h.patch("<p></p>")
  h.patch("<p>One two</p>")
  assert.equal(h.seen(), "One")
  h.unmount()
})

test("text that is complete is just there, and so is all text with reduced motion", () => {
  const done = answer("<p>One two</p>", false)
  assert.equal(done.seen(), "One two")
  assert.equal(done.caret(), null)
  done.patch("<p>One two three</p>", false)
  assert.equal(done.seen(), "One two three")
  assert.equal(done.status.textContent, "", "nothing was written, so nothing is ready")
  done.unmount()

  const h = answer("<p></p>")
  calm(h)
  h.patch("<p>One two three</p>")
  assert.equal(h.seen(), "One two three")
  h.unmount()
})

test("does not type while the tab is hidden, or after it is gone", () => {
  const h = answer("<p></p>")
  const hide = (hidden) => {
    Object.defineProperty(h.document, "hidden", { configurable: true, value: hidden })
    h.document.dispatchEvent(new h.window.Event("visibilitychange"))
  }
  h.patch("<p>One two three four</p>")
  hide(true)
  pass(500)
  assert.equal(h.seen(), "One")
  hide(false)
  assert.equal(h.seen(), "One two")
  h.hook.destroyed()
  pass(500)
  hide(false)
  assert.equal(h.seen(), "One two")
  h.unmount()
})

// ---- LanternAgentStream

test("a selection stays while selected_text types", () => {
  const h = mountHook(hooks.LanternAgentStream, `<span data-text="One two three four" data-streaming>One</span>`)
  pass(90)
  const range = h.document.createRange()
  range.setStart(h.el.firstChild, 0)
  range.setEnd(h.el.firstChild, 3)
  h.el.dataset.text += " five"
  h.hook.updated()
  pass(200)
  assert.equal(range.toString(), "One")
  assert.equal(h.el.textContent, "One two three four five")
  h.unmount()
})

// ---- LanternAgentSent

const sent = () => {
  const h = mountHook(
    hooks.LanternAgentSent,
    `<div><p>Cones?</p><div><button data-edit>Edit</button></div>
     <form><textarea required></textarea><button type="reset">Cancel</button><button>Send</button></form></div>`,
  )
  const field = h.el.querySelector("textarea")
  const sends = []
  h.el.addEventListener("submit", (event) => {
    event.preventDefault()
    sends.push(field.value)
  })
  return { ...h, field, sends, edit: () => h.el.querySelector("[data-edit]").click(), editing: () => h.el.hasAttribute("data-editing") }
}

test("edits a sent message and sends it with Enter", () => {
  const h = sent()
  h.edit()
  assert.ok(h.editing())
  assert.equal(h.document.activeElement, h.field)
  assert.deepEqual([h.field.value, h.field.selectionStart], ["Cones?", 6])
  keydown(h.field, "Enter", { shiftKey: true })
  keydown(h.field, "Enter", { isComposing: true })
  assert.deepEqual(h.sends, [])
  type(h.field, "Cups?")
  assert.ok(keydown(h.field, "Enter").defaultPrevented)
  assert.deepEqual(h.sends, ["Cups?"])
  assert.ok(!h.editing())
  assert.equal(h.document.activeElement, h.el.querySelector("[data-edit]"))
  h.edit()
  assert.equal(h.field.value, "Cups?", "a text the server did not take is still there")
  h.unmount()
})

test("Escape and Cancel give the old text back, a new text from the server wins", () => {
  const h = sent()
  h.edit()
  type(h.field, "Cups?")
  keydown(h.field, "Escape", { isComposing: true })
  assert.ok(h.editing())
  keydown(h.field, "Escape")
  assert.ok(!h.editing())
  h.edit()
  assert.equal(h.field.value, "Cones?")
  h.el.querySelector("[type=reset]").click()
  assert.ok(!h.editing())
  h.el.querySelector("p").textContent = "Bowls?"
  h.edit()
  assert.equal(h.field.value, "Bowls?")
  assert.deepEqual(h.sends, [])
  h.unmount()
})

// ---- LanternAgentSelection

const select = (state = "idle", content = `<p id="p">One two two</p><p>Three</p>`, attrs = "") => {
  const observers = []
  for (const name of ["ResizeObserver", "MutationObserver"])
    globalThis[name] = class {
      observe() { observers.push(this) }
      disconnect() { observers.splice(0) }
    }
  const outer = mountHook(
    { mounted() {} }, // it takes the first element, and the hook needs a page with more in it
    `<div><div data-event="edit" data-state="${state}" ${attrs}>
      <div class="lui-agent-selection-text" tabindex="0">${content}</div>
      <div class="lui-agent-selection-bar" tabindex="-1">
        <form><input name="prompt"><button type="submit">Send</button></form>
        <button data-action="explain">Explain</button><button class="lui-agent-selection-arrow" aria-expanded="false"></button>
      </div></div><p id="out">Out</p></div>`.replace(/>\s+</g, "><"),
  )
  const { window, document } = outer
  const el = outer.el.firstElementChild
  const context = Object.assign(Object.create(hooks.LanternAgentSelection), {
    el,
    pushEvent: outer.hook.pushEvent,
    pushEventTo: outer.hook.pushEventTo,
  })
  globalThis.AbortController = window.AbortController
  globalThis.getSelection = () => window.getSelection()
  globalThis.requestAnimationFrame = (fn) => (fn(), 1)
  globalThis.cancelAnimationFrame = () => {}
  const box = { left: 100, width: 40, right: 140, bottom: 20 }
  window.Range.prototype.getClientRects = () => [box]
  window.Range.prototype.getBoundingClientRect = () => box
  window.Element.prototype.getClientRects = () => [box]
  window.Element.prototype.getBoundingClientRect = () => ({ left: 0, top: 0, width: 0 })
  window.Element.prototype.animate = () => {}
  // By word, as the browser does it: enough for text in one element.
  window.Selection.prototype.modify = function (alter, direction) {
    const node = this.focusNode.nodeType === 3 ? this.focusNode : document.createTreeWalker(this.focusNode, 4).nextNode()
    const at = this.focusNode === node ? this.focusOffset : 0
    const ends = [...node.data.matchAll(direction === "forward" ? /\w+/g : /\b\w/g)].map((m) => m.index + (direction === "forward" ? m[0].length : 0))
    const to = direction === "forward" ? ends.find((end) => end > at) : ends.findLast((end) => end < at)
    alter === "move" ? this.collapse(node, to ?? 0) : this.extend(node, to ?? node.data.length)
  }
  context.mounted()
  const [text, bar] = el.children
  const range = (node, from, to, end = node) => {
    window.getSelection().setBaseAndExtent(node, from, end, to)
    pass(200)
  }
  const patch = (state, change = () => {}) => {
    context.beforeUpdate()
    el.dataset.state = state
    change()
    context.updated()
  }
  return {
    ...outer, hook: context, el, text, bar, range, patch, observers,
    first: () => document.getElementById("p").firstChild,
    isOpen: () => bar.hasAttribute("data-open"),
    unmount() {
      context.destroyed()
      outer.unmount()
    },
  }
}

test("a selection opens the bar, and an action sends the passage and where it is", () => {
  const h = select()
  assert.ok(!h.isOpen())
  h.range(h.first(), 7, 11) // the second "two", and the space before it
  assert.ok(h.isOpen())
  assert.deepEqual([...marks], ["two"])
  h.bar.querySelector("[data-action]").click()
  assert.deepEqual(h.pushEvent, [
    { event: "edit", payload: { action: "explain", text: "two", in: "p", before: "One two ", prompt: undefined } },
  ])
  assert.ok(h.isOpen(), "it stays until the server has answered")
  h.reply()
  assert.ok(!h.isOpen())
  h.unmount()
})

test("nothing opens for a selection outside, half outside, or of white space", () => {
  const h = select()
  h.range(h.document.getElementById("out").firstChild, 0, 3)
  h.range(h.first(), 3, 4)
  h.range(h.document.getElementById("out").firstChild, 1, 3, h.first())
  assert.ok(!h.isOpen())
  h.unmount()
})

test("waits until the finger or the button is up", () => {
  const h = select()
  const pointer = (type, target = h.text) => target.dispatchEvent(new h.window.Event(type, { bubbles: true }))
  pointer("pointerdown")
  h.range(h.first(), 0, 3)
  assert.ok(!h.isOpen())
  pointer("pointerup")
  pass(1)
  assert.ok(h.isOpen())
  pointer("pointerdown", h.bar)
  assert.ok(h.isOpen(), "using the bar keeps it")
  pointer("pointerup", h.bar)
  pointer("pointerdown", h.document.body)
  assert.ok(!h.isOpen())
  h.unmount()
})

test("arrows select words, Shift takes more, Escape closes and goes back to the text", () => {
  const h = select()
  const chosen = () => h.window.getSelection().toString().trim()
  h.text.focus()
  assert.ok(keydown(h.text, "ArrowRight").defaultPrevented)
  assert.equal(chosen(), "One")
  assert.ok(h.isOpen())
  keydown(h.text, "ArrowRight")
  assert.equal(chosen(), "two")
  keydown(h.text, "ArrowRight", { shiftKey: true })
  assert.equal(chosen(), "two two")
  keydown(h.text, "ArrowLeft")
  assert.equal(chosen(), "One")
  assert.ok(!keydown(h.text, "ArrowRight", { metaKey: true }).defaultPrevented)
  assert.ok(!keydown(h.text, "Tab").defaultPrevented)
  h.bar.querySelector("input").focus()
  assert.ok(keydown(h.bar.querySelector("input"), "Escape").defaultPrevented)
  assert.ok(!h.isOpen())
  assert.equal(h.document.activeElement, h.text)
  assert.ok(!keydown(h.text, "Escape").defaultPrevented, "the next Escape is not ours")
  h.unmount()
})

// Escape is pressed anywhere inside a dialog. As Zag does it: on the document, after the window.
const dialog = (h) => {
  const closed = []
  h.document.addEventListener("keydown", (event) => event.key === "Escape" && !event.defaultPrevented && closed.push(1), true)
  return closed
}

test("Escape closes the bar or the edit, and not the dialog around it", () => {
  const h = select()
  const closed = dialog(h)
  h.range(h.first(), 0, 3)
  assert.equal(layers.topLayer(), h.bar, "one Escape, one layer")
  keydown(h.document.body, "Escape")
  assert.ok(!h.isOpen())
  assert.deepEqual(closed, [])
  assert.equal(layers.topLayer(), undefined)
  keydown(h.document.body, "Escape")
  assert.deepEqual(closed, [1])
  // Something that opened later goes first.
  h.range(h.first(), 4, 7)
  layers.claimEscape(h.document.getElementById("out"))
  keydown(h.document.body, "Escape")
  assert.ok(h.isOpen())
  layers.leaveLayer(h.document.getElementById("out"))
  h.unmount()

  const s = sent()
  const shut = dialog(s)
  s.edit()
  keydown(s.field, "Escape")
  assert.ok(!s.editing())
  assert.deepEqual(shut, [])
  keydown(s.document.activeElement, "Escape")
  assert.deepEqual(shut, [1])
  s.unmount()
})

test("the focus goes to the text when an action has closed the bar", () => {
  const h = select()
  h.range(h.first(), 0, 3)
  const button = h.bar.querySelector("[data-action]")
  button.focus()
  button.click()
  h.reply()
  assert.equal(h.document.activeElement, h.text)
  h.unmount()
})

test("a prompt is sent only with words in it, and typing makes room for them", () => {
  const h = select("idle", undefined, `data-target="3"`)
  h.range(h.first(), 0, 3)
  const input = h.bar.querySelector("input")
  const submit = () => h.bar.querySelector("form").dispatchEvent(new h.window.Event("submit", { bubbles: true, cancelable: true }))
  type(input, "  ")
  submit()
  assert.ok(!h.bar.hasAttribute("data-typing"))
  assert.deepEqual(h.pushEventTo, [])
  type(input, " Shorter ")
  assert.ok(h.bar.hasAttribute("data-typing"))
  submit()
  assert.deepEqual(h.pushEventTo, [
    { target: "3", event: "edit", payload: { action: "prompt", text: "One", in: "p", before: "", prompt: "Shorter" } },
  ])
  h.reply()
  assert.equal(input.value, "")
  assert.ok(!h.bar.hasAttribute("data-typing"))
  h.unmount()
})

test("the arrow shows more actions and hides them again", () => {
  const h = select()
  const arrow = h.bar.querySelector(".lui-agent-selection-arrow")
  arrow.click()
  assert.deepEqual([arrow.getAttribute("aria-expanded"), h.bar.hasAttribute("data-more")], ["true", true])
  arrow.click()
  assert.deepEqual([arrow.getAttribute("aria-expanded"), h.bar.hasAttribute("data-more")], ["false", false])
  h.unmount()
})

test("a patch keeps the bar open, what is typed and the passage, also when it moved", () => {
  const h = select()
  h.range(h.first(), 4, 7)
  type(h.bar.querySelector("input"), "Sho")
  h.patch("idle", () => (h.document.getElementById("p").innerHTML = "Number One <b>tw</b>o"))
  assert.ok(h.isOpen())
  assert.equal(h.bar.querySelector("input").value, "Sho")
  assert.deepEqual([...marks], ["two"])
  h.bar.querySelector("[data-action]").click()
  assert.equal(h.pushEvent[0].payload.before, "Number One ")
  h.unmount()
})

test("follows a mark from the server through working and review, and keeps the focus", () => {
  const h = select()
  h.range(h.first(), 4, 7)
  const button = h.bar.querySelector("[data-action]")
  button.focus()
  h.bar.toggleAttribute("data-more", true)
  const buttons = (html) => () => (h.bar.innerHTML = html)
  h.patch("working", () => {
    buttons("<span>Editing</span>")()
    h.document.getElementById("p").innerHTML = `One <span class="lui-agent-selected" data-text="2">2</span> two`
  })
  assert.ok(h.isOpen())
  assert.equal(h.document.activeElement, h.bar)
  assert.ok(!h.bar.hasAttribute("data-more"))
  assert.equal(marks.size, 0, "the mark is the server's now")
  keydown(h.bar, "Escape")
  h.document.body.dispatchEvent(new h.window.Event("pointerdown", { bubbles: true }))
  assert.ok(h.isOpen(), "work under way cannot be dismissed")
  h.patch("review", buttons(`<button data-action="keep">Keep</button>`))
  h.bar.querySelector("button").focus()
  h.bar.querySelector("button").click()
  assert.deepEqual(h.pushEvent[0].payload, { action: "keep", text: "2", in: "p", before: "One ", prompt: undefined })
  h.patch("idle", () => (h.document.getElementById("p").innerHTML = "One 2 two"))
  assert.ok(!h.isOpen())
  assert.equal(h.document.activeElement, h.text)
  h.unmount()
})

test("a passage the server suggests has its bar from the start, and another selection takes over", () => {
  const h = select("idle", `<p id="p">One <span class="lui-agent-selected" data-text="two">two</span> three</p>`)
  assert.ok(h.isOpen())
  h.range(h.first(), 0, 3)
  h.bar.querySelector("[data-action]").click()
  assert.equal(h.pushEvent[0].payload.text, "One")
  h.unmount()
})

test("the bar stays inside the text, or inside the window when the text is too narrow", () => {
  const h = select()
  let host = { left: 50, right: 90, top: 0, width: 40 }
  h.el.getBoundingClientRect = () => host
  Object.defineProperty(h.document.documentElement, "clientWidth", { value: 390 })
  Object.defineProperty(h.bar, "offsetWidth", { value: 300 })
  h.range(h.first(), 0, 3)
  assert.match(h.bar.style.transform, /^translate3d\(108px, 28px, 0\)/)
  host = { left: 50, right: 850, top: 0, width: 800 }
  h.range(h.first(), 4, 7)
  assert.match(h.bar.style.transform, /^translate3d\(150px, 28px, 0\)/)
  h.unmount()
  assert.deepEqual(h.observers, [])
  assert.equal(marks.size, 0)
})
