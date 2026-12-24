import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

// File URL (not data:) so the bundle's static ./chunks/* import resolves.
const module = await import(new URL("../../priv/static/lantern_ui_hooks.js", import.meta.url))
const { LanternMessageScroller } = module

class Element {
  constructor(document, tag = "div") {
    this.ownerDocument = document
    this.tagName = tag.toUpperCase()
    this.nodeType = 1
    this.children = []
    this.parentElement = null
    this.attributes = new Map()
    this.dataset = {}
    this.listeners = new Map()
    this.scrollTop = 0
    this.scrollHeight = 0
    this.clientHeight = 100
    this.offsetTop = 0
  }

  append(...children) {
    for (const child of children) {
      child.parentElement = this
      this.children.push(child)
    }
  }

  setAttribute(name, value) {
    const stringValue = String(value)
    this.attributes.set(name, stringValue)
    if (name.startsWith("data-")) {
      const key = name.slice(5).replace(/-([a-z])/g, (_m, c) => c.toUpperCase())
      this.dataset[key] = stringValue
    }
  }

  getAttribute(name) { return this.attributes.get(name) ?? null }
  hasAttribute(name) { return this.attributes.has(name) }
  removeAttribute(name) { this.attributes.delete(name) }

  matches(selector) {
    const match = /^\[([^=]+)="([^"]+)"\]$/.exec(selector)
    return Boolean(match && this.getAttribute(match[1]) === match[2])
  }

  closest(selector) {
    let current = this
    while (current) {
      if (current.matches(selector)) return current
      current = current.parentElement
    }
    return null
  }

  querySelectorAll(selector) {
    const found = []
    const visit = (element) => {
      for (const child of element.children) {
        if (child.matches(selector)) found.push(child)
        visit(child)
      }
    }
    visit(this)
    return found
  }

  querySelector(selector) { return this.querySelectorAll(selector)[0] ?? null }

  addEventListener(type, listener) {
    this.listeners.set(type, [...(this.listeners.get(type) ?? []), listener])
  }

  removeEventListener(type, listener) {
    this.listeners.set(type, (this.listeners.get(type) ?? []).filter((item) => item !== listener))
  }

  dispatchEvent(event) {
    if (!event.target) event.target = this
    let current = this
    do {
      event.currentTarget = current
      for (const listener of [...(current.listeners.get(event.type) ?? [])]) listener(event)
      current = event.bubbles ? current.parentElement : null
    } while (current)
  }

  click() { this.dispatchEvent({ type: "click", bubbles: true, target: null }) }
}

class Document {
  constructor() {
    this.body = new Element(this, "body")
    this.listeners = new Map()
    this.visibilityState = "visible"
  }
  createElement(tag) { return new Element(this, tag) }
  addEventListener(type, listener) {
    this.listeners.set(type, [...(this.listeners.get(type) ?? []), listener])
  }
  removeEventListener(type, listener) {
    this.listeners.set(type, (this.listeners.get(type) ?? []).filter((item) => item !== listener))
  }
}

let observerCallback
let observerInstance
class Observer {
  constructor(callback) {
    observerCallback = callback
    observerInstance = this
    this.disconnected = false
  }
  observe() {}
  disconnect() { this.disconnected = true }
}

function setup({ follow = true, peek = 40, reducedMotion = false } = {}) {
  const document = new Document()
  const root = new Element(document)
  root.setAttribute("phx-hook", "LanternMessageScroller")
  root.setAttribute("data-follow", String(follow))
  root.setAttribute("data-peek", String(peek))
  const viewport = new Element(document)
  viewport.setAttribute("data-part", "viewport")
  const content = new Element(document)
  content.setAttribute("data-part", "content")
  const button = new Element(document, "button")
  button.setAttribute("data-part", "jump-latest")
  root.append(viewport, button)
  viewport.append(content)
  globalThis.document = document
  globalThis.window = { matchMedia() { return { matches: reducedMotion } } }
  globalThis.MutationObserver = Observer
  globalThis.requestAnimationFrame = (callback) => callback()
  const sizes = { watching: false }
  globalThis.ResizeObserver = class {
    constructor(callback) { sizes.change = callback }
    observe() { sizes.watching = true; sizes.change() }
    disconnect() { sizes.watching = false }
  }
  const hook = Object.create(LanternMessageScroller)
  hook.el = root
  hook.mounted()
  return { hook, root, viewport, content, button, document, sizes, observer: observerInstance }
}

afterEach(() => {
  delete globalThis.document
  delete globalThis.window
  delete globalThis.MutationObserver
  delete globalThis.requestAnimationFrame
  delete globalThis.ResizeObserver
  observerCallback = null
  observerInstance = null
})

test("follow mode scrolls to the bottom on mount", () => {
  const { hook, viewport, button } = setup()
  viewport.scrollHeight = 800
  // The mount callback runs immediately in this harness; changing dimensions
  // and invoking the observer models the first server-rendered content batch.
  observerCallback([{ addedNodes: [] }])
  assert.equal(hook.following, true)
  assert.equal(viewport.scrollTop, 800)
  assert.equal(button.dataset.active, "false")
})

test("content growth while following stays pinned to the bottom", () => {
  const { hook, viewport, content } = setup()
  viewport.scrollHeight = 500
  hook.scrollToBottom()
  viewport.scrollHeight = 900
  observerCallback([{ addedNodes: [content.ownerDocument.createElement("div")] }])
  assert.equal(viewport.scrollTop, 900)
})

test("a transcript in a dialog starts at the newest message when the dialog opens", () => {
  const { viewport, sizes } = setup()
  assert.equal(viewport.scrollTop, 0)
  viewport.scrollHeight = 800
  sizes.change()
  assert.equal(viewport.scrollTop, 800)

  // Someone who reads older messages stays there when the size changes.
  viewport.scrollTop = 200
  viewport.dispatchEvent({ type: "scroll", bubbles: false, target: null })
  sizes.change()
  assert.equal(viewport.scrollTop, 200)
})

test("scrolling away disables following and marks the jump button active", () => {
  const { hook, viewport, content, button, root } = setup()
  viewport.scrollHeight = 900
  hook.scrollToBottom()
  viewport.scrollTop = 200
  viewport.dispatchEvent({ type: "scroll", bubbles: false, target: null })
  assert.equal(root.dataset.scrollable, "true")
  assert.equal(hook.following, false)
  assert.equal(button.dataset.active, "true")

  const scrollTop = viewport.scrollTop
  hook.atBottom = true
  viewport.scrollHeight = 1_100
  observerCallback([{ addedNodes: [content.ownerDocument.createElement("div")] }])
  assert.equal(viewport.scrollTop, scrollTop)
})

test("a page that takes room right after the scroll is not a reader who left", () => {
  const { hook, viewport, sizes } = setup()
  viewport.clientHeight = 700
  viewport.scrollHeight = 1_600
  let top = 0 // stops at the end, as in a browser
  Object.defineProperty(viewport, "scrollTop", { get: () => top, set: (to) => { top = Math.min(to, viewport.scrollHeight - viewport.clientHeight) } })
  hook.scrollToBottom()

  // The event of that scroll comes when a bar above has already made the view smaller.
  viewport.clientHeight = 650
  viewport.dispatchEvent({ type: "scroll", bubbles: false, target: null })
  assert.equal(hook.following, true)
  sizes.change()
  assert.equal(viewport.scrollTop, 950)
})

test("scrolling back down resumes following", () => {
  const { hook, viewport } = setup()
  viewport.scrollHeight = 900
  hook.scrollToBottom()
  viewport.scrollTop = 200
  viewport.dispatchEvent({ type: "scroll", bubbles: false, target: null })
  assert.equal(hook.following, false)
  viewport.scrollTop = 800
  viewport.dispatchEvent({ type: "scroll", bubbles: false, target: null })
  assert.equal(hook.following, true)
})

test("jump button re-follows and scrolls to the bottom", () => {
  const { hook, viewport, button, content } = setup({ follow: false })
  viewport.scrollHeight = 700
  viewport.scrollTop = 200
  button.click()
  assert.equal(hook.following, true)
  assert.equal(viewport.scrollTop, 700)

  viewport.scrollHeight = 900
  observerCallback([{ addedNodes: [content.ownerDocument.createElement("div")] }])
  assert.equal(viewport.scrollTop, 900)
})

test("a new scroll anchor lands near the top using the peek offset", () => {
  const { hook, viewport, content, document } = setup({ peek: 60 })
  viewport.scrollHeight = 800
  hook.scrollToBottom()
  const anchor = new Element(document)
  anchor.setAttribute("data-scroll-anchor", "true")
  anchor.offsetTop = 420
  content.append(anchor)
  observerCallback([{ addedNodes: [anchor] }])
  assert.equal(viewport.scrollTop, 360)
})

test("destroyed removes all registered listeners and supports re-mounting", () => {
  const { hook, root, viewport, button, sizes, observer, document } = setup()
  hook.following = false
  hook.destroyed()
  assert.equal(observer.disconnected, true)
  assert.equal(document.listeners.get("visibilitychange")?.length ?? 0, 0)
  assert.equal(root.listeners.get("click")?.length ?? 0, 0)
  assert.equal(viewport.listeners.get("scroll")?.length ?? 0, 0)
  assert.equal(sizes.watching, false)
  button.click()
  assert.equal(hook.following, false)
  assert.doesNotThrow(() => setup())
})

test("reduced motion removes the autoscrolling marker without waiting for animation", () => {
  const { hook, viewport, root } = setup({ reducedMotion: true })
  viewport.scrollHeight = 700
  hook.scrollToBottom()
  assert.equal(viewport.scrollTop, 700)
  assert.equal(root.hasAttribute("data-autoscrolling"), false)
})

test("a server patch keeps the jump button visible while scrolled up", () => {
  const { hook, viewport, button, root } = setup()
  viewport.scrollHeight = 900
  viewport.scrollTop = 200
  viewport.dispatchEvent({ type: "scroll", bubbles: false, target: null })
  // LiveView restores the server markup, then calls updated().
  button.setAttribute("data-active", "false")
  delete root.dataset.scrollable
  hook.updated()
  assert.equal(button.dataset.active, "true")
  assert.equal(root.dataset.scrollable, "true")
})

test("jumping from the keyboard moves focus to the transcript before the button hides", () => {
  const { viewport, button, document } = setup()
  let focused = null
  viewport.focus = () => { focused = viewport }
  button.closest = () => button
  document.activeElement = button
  viewport.scrollHeight = 900
  button.click()
  assert.equal(focused, viewport)
  assert.equal(viewport.scrollTop, 900)
})

test("earlier messages come in above and the reader stays where they are", () => {
  const { hook, root, viewport, content, document } = setup()
  viewport.scrollHeight = 500
  const add = (y) => {
    const item = new Element(document)
    item.setAttribute("data-part", "item")
    item.isConnected = true
    item.y = y
    item.getBoundingClientRect = () => ({ top: item.y - viewport.scrollTop, bottom: item.y + 50 - viewport.scrollTop })
    content.append(item)
    return item
  }
  viewport.getBoundingClientRect = () => ({ top: 0, bottom: 100 })
  const [first, second] = [add(0), add(60)]
  const earlier = new Element(document, "button")
  earlier.setAttribute("data-part", "earlier")
  root.append(earlier)

  viewport.scrollTop = 55
  earlier.click()
  assert.equal(hook.following, false)
  hook.beforeUpdate()
  first.y += 300
  second.y += 300
  hook.updated()
  assert.equal(viewport.scrollTop, 355)

  // Who follows the end is not held.
  hook.following = true
  hook.beforeUpdate()
  second.y += 100
  hook.updated()
  assert.equal(viewport.scrollTop, 355)
})
