// The shared behaviours of LanternUI.Agent, with a clock and a tab the test controls.
import assert from "node:assert/strict"
import { mock, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import hooks from "./helpers/agent.mjs"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream } = hooks

// Mounts, runs `fn` with `pass(ms)` and `hide(bool)`, and checks that no timer is left behind.
const drive = (hook, html, fn) => {
  let now = 0
  mock.timers.enable({ apis: ["setInterval"] })
  mock.method(performance, "now", () => now)
  const h = mountHook(hook, html)
  const pass = (ms) => {
    for (let i = 0; i < ms; i++) {
      now++
      mock.timers.tick(1)
    }
  }
  const hide = (hidden) => {
    Object.defineProperty(h.document, "hidden", { configurable: true, value: hidden })
    h.document.dispatchEvent(new h.window.Event("visibilitychange"))
  }
  try {
    fn(h, pass, hide)
    h.hook.destroyed?.()
    const last = h.el.textContent
    pass(500)
    hide(false)
    pass(500)
    assert.equal(h.el.textContent, last, "still running after destroyed")
  } finally {
    h.unmount()
    mock.reset()
    mock.timers.reset()
  }
}

test("LanternAgentTimer counts on through patches and restarts on a new time", () => {
  drive(LanternAgentTimer, `<span data-ms="1000"></span>`, (h, pass) => {
    pass(1500)
    assert.equal(h.el.textContent, "2.5s")
    h.hook.updated()
    assert.equal(h.el.textContent, "2.5s")
    h.el.dataset.ms = "9000"
    h.hook.updated()
    pass(200)
    assert.equal(h.el.textContent, "9.2s")
    h.el.dataset.ms = "62300"
    h.hook.updated()
    assert.equal(h.el.textContent, "1m 2.3s") // as LanternUI.Agent.Parts.clock/2 writes it
  })
})

// The same table as in test/lantern_ui/agent/agent_test.exs. The page is German, and the server
// writes no other words than these: the first tick may not change them.
test("LanternAgentTimer goes on to hours at 60 minutes and to days at 24 hours", () => {
  for (const [ms, tenths, clock] of [
    [59_900, "59.9s", "0:59"],
    [60_000, "1m 0.0s", "1:00"],
    [3_599_900, "59m 59.9s", "59:59"],
    [3_600_000, "1h 0m", "1:00:00"],
    [57_600_000, "16h 0m", "16:00:00"],
    [86_399_900, "23h 59m", "23:59:59"],
    [86_400_000, "1d 0h", "1d 0h"],
    [183_600_000, "2d 3h", "2d 3h"],
  ]) {
    for (const [format, words] of [["tenths", tenths], ["clock", clock]]) {
      drive(LanternAgentTimer, `<span lang="de" data-ms="${ms}" data-format="${format}"></span>`, (h) => {
        assert.equal(h.el.textContent, words)
      })
    }
  }
})

test("LanternAgentTimer that counts down goes from hours to minutes", () => {
  drive(LanternAgentTimer, `<span data-ms="3600000" data-format="clock" data-down></span>`, (h, pass) => {
    assert.equal(h.el.textContent, "1:00:00")
    pass(200)
    assert.equal(h.el.textContent, "59:59")
  })
})

test("LanternAgentTimer rests while the tab is hidden and is right when it is back", () => {
  drive(LanternAgentTimer, `<span data-ms="0"></span>`, (h, pass, hide) => {
    pass(1000)
    hide(true)
    pass(5000)
    assert.equal(h.el.textContent, "1.0s")
    hide(false)
    assert.equal(h.el.textContent, "6.0s")
  })
})

test("LanternAgentTimer counts down to zero", () => {
  drive(LanternAgentTimer, `<span data-ms="65000" data-format="recording"></span>`, (h) => {
    assert.equal(h.el.textContent, "01:05")
  })
  drive(LanternAgentTimer, `<span data-ms="65000" data-down data-format="clock"></span>`, (h, pass) => {
    pass(5000)
    assert.equal(h.el.textContent, "1:00")
    pass(70000)
    assert.equal(h.el.textContent, "0:00")
  })
})

test("LanternAgentStream types what arrives, never half an emoji, and stops", () => {
  drive(LanternAgentStream, `<span data-text="Hello 🍦 cone" data-streaming></span>`, (h, pass) => {
    const seen = new Set()
    for (let i = 0; i < 100; i++) {
      pass(1)
      seen.add(h.el.textContent)
    }
    assert.ok(seen.size > 4)
    for (const text of seen) assert.ok(text.isWellFormed(), `half an emoji in ${text}`)
    assert.equal(h.el.textContent, "Hello 🍦 cone")
    const caret = h.el.querySelector(".lui-agent-stream-caret")
    assert.ok(caret.hasAttribute("data-busy"))

    h.el.dataset.text += " and more"
    h.hook.updated()
    assert.match(h.el.textContent, /^Hello 🍦 cone/, "text already shown must not start again")
    pass(200)
    assert.equal(h.el.textContent, "Hello 🍦 cone and more")
    delete h.el.dataset.streaming
    h.hook.updated()
    assert.ok(!caret.hasAttribute("data-busy"))

    h.el.dataset.text = "New"
    h.hook.updated()
    assert.equal(h.el.textContent, "Ne")
    pass(50)
    assert.equal(h.el.textContent, "New")
  })
})

test("LanternAgentStream shows complete text at once, and all text with reduced motion", () => {
  drive(LanternAgentStream, `<span data-text="Done"></span>`, (h) => {
    assert.equal(h.el.textContent, "Done")
    h.window.matchMedia = () => ({ matches: true })
    h.el.dataset.text = "Done and more"
    h.hook.updated()
    assert.equal(h.el.textContent, "Done and more")
  })
})

test("LanternAgentHeight follows the height of its content until it is destroyed", () => {
  let measure
  let watching = null
  globalThis.ResizeObserver = class {
    constructor(fn) { measure = fn }
    observe(el) { watching = el }
    disconnect() { watching = null }
  }
  const h = mountHook(LanternAgentHeight, `<div><div>Steps</div></div>`)
  const content = h.el.firstElementChild
  let height = 40
  Object.defineProperty(content, "offsetHeight", { get: () => height })
  assert.equal(watching, content)
  height = 90
  measure()
  assert.equal(h.el.style.getPropertyValue("--lui-agent-height"), "90px")
  h.unmount()
  assert.equal(watching, null)
})

test("folded steps use the first observer size without forcing layout at mount", () => {
  let measure
  globalThis.ResizeObserver = class {
    constructor(fn) { measure = fn }
    observe(content) {
      Object.defineProperty(content, "offsetHeight", { get: () => assert.fail("forced layout") })
    }
    disconnect() {}
  }
  const h = mountHook(LanternAgentHeight, `<div data-open="false"><div>Steps</div></div>`)
  assert.equal(h.el.style.getPropertyValue("--lui-agent-height"), "")
  measure([{ borderBoxSize: [{ blockSize: 48 }] }])
  assert.equal(h.el.style.getPropertyValue("--lui-agent-height"), "48px")
  h.unmount()
})

test("LanternAgentGlide follows pointer and focus, and goes back to the active row", () => {
  let resized
  let watching = false
  globalThis.ResizeObserver = class {
    constructor(fn) { resized = fn }
    observe() { watching = true }
    disconnect() { watching = false }
  }
  const h = mountHook(
    LanternAgentGlide,
    `<div><i></i><button data-glide-row>A</button><button data-glide-row data-active><b>B</b></button></div>`,
  )
  try {
    const [a, b] = h.el.querySelectorAll("button")
    for (const [row, top] of [[a, 0], [b, 30]]) {
      Object.defineProperty(row, "offsetTop", { value: top })
      Object.defineProperty(row, "offsetHeight", { value: 28 })
    }
    const mark = h.el.firstElementChild
    const fire = (target, type, init) => target.dispatchEvent(new h.window.MouseEvent(type, { bubbles: true, ...init }))
    const where = () => [mark.style.top, mark.style.opacity].join(" ")

    fire(a, "pointerover")
    assert.equal(where(), "0px 1")
    h.el.dispatchEvent(new h.window.MouseEvent("pointerleave"))
    assert.equal(where(), "30px 1")
    a.focus()
    assert.equal(where(), "0px 1")
    b.focus()
    assert.equal(where(), "30px 1")
    a.focus()
    a.blur()
    assert.equal(where(), "30px 1")

    b.removeAttribute("data-active")
    h.hook.updated()
    assert.equal(mark.style.opacity, "0")

    // In a closed dialog nothing has a size. The highlight waits until it shows.
    b.setAttribute("data-active", "")
    b.checkVisibility = () => false
    h.hook.updated()
    assert.equal(mark.style.opacity, "0")
    b.checkVisibility = () => true
    resized()
    assert.equal(where(), "30px 1")
    h.hook.destroyed()
    assert.equal(watching, false)
  } finally {
    h.unmount()
  }
})
