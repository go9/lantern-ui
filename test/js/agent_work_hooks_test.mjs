// The hooks of task_plan, tool_chips, agent_screen and agent_avatar, as a person drives them.
import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook, type } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const mount = (hook, html, fn) => {
  const h = mountHook(hook, html)
  h.window.matchMedia = () => ({ matches: true }) // reduced motion: each change is there at once
  h.fire = (target, name, init) => target.dispatchEvent(new h.window.MouseEvent(name, { bubbles: true, ...init }))
  try {
    return fn(h)
  } finally {
    h.unmount()
  }
}

const plan = (attrs = "") => `<section id="p" data-state="proposed" data-on-edit="edit" ${attrs}>
  <span data-part="moved"></span>
  <button data-part="open">Plan finished</button>
  <button data-part="fold">Fold</button>
  <ol class="lui-agent-plan-steps">
    <li data-id="a"><span data-part="title"> Pull sales </span></li>
    <li data-id="b"><span data-part="title">Compare</span></li>
    <li data-id="c"><span data-part="title">Order</span></li>
  </ol>
  <ol data-part="list"><li hidden><button data-part="grip" aria-label="Move step"></button><input aria-label="Step"><button data-part="remove" aria-label="Remove step"></button></li></ol>
  <button data-part="add">Add</button><button data-part="edit">Edit</button><button data-part="run">Run</button>
</section>`

const editing = (fn, attrs) =>
  mount(hooks.LanternAgentTaskPlan, plan(attrs), (h) => {
    h.part = (name) => h.el.querySelector(`:scope > [data-part=${name}]`)
    h.inputs = () => [...h.el.querySelectorAll("[data-part=list] li:not([hidden]) input")]
    h.titles = () => h.inputs().map((input) => input.value)
    h.part("edit").click()
    fn(h)
  })

test("task_plan: the steps become fields, and go back as a list when the person finishes", () => {
  editing((h) => {
    assert.ok(h.el.hasAttribute("data-editing"))
    assert.deepEqual(h.titles(), ["Pull sales", "Compare", "Order"])
    assert.equal(h.inputs()[1].getAttribute("aria-label"), "Step 2")
    assert.equal(h.inputs()[1].nextElementSibling.getAttribute("aria-label"), "Remove step 2: Compare")

    type(h.inputs()[1], " Compare weekends ")
    h.part("add").click()
    assert.equal(h.document.activeElement, h.inputs()[3])
    h.part("add").click() // an empty step is left out
    type(h.inputs()[3], "Call them")
    h.hook.updated()
    assert.ok(h.el.hasAttribute("data-editing"), "a patch must not end it")
    assert.deepEqual(h.pushEvent, [])

    h.part("edit").click()
    assert.deepEqual(h.pushEvent, [{
      event: "edit",
      payload: {
        steps: [
          { id: "a", title: "Pull sales" },
          { id: "b", title: "Compare weekends" },
          { id: "c", title: "Order" },
          { id: null, title: "Call them" },
        ],
      },
    }])
    assert.ok(h.el.hasAttribute("data-editing"), "the edited list shows until the answer is in the page")
    h.reply()
    assert.ok(!h.el.hasAttribute("data-editing"))
  })
})

test("task_plan: Run sends the list first, to phx-target", () => {
  editing((h) => {
    h.part("run").click()
    assert.equal(h.pushEventTo[0].target, "#here")
    assert.equal(h.pushEventTo[0].payload.steps.length, 3)
    assert.deepEqual(h.pushEvent, [])
  }, `phx-target="#here"`)
  mount(hooks.LanternAgentTaskPlan, plan(), (h) => {
    h.el.querySelector("[data-part=run]").click()
    assert.deepEqual(h.pushEvent, [], "nothing was edited")
  })
})

test("task_plan: Enter adds below, Backspace removes an empty step, never the last", () => {
  editing((h) => {
    h.inputs()[0].focus()
    keydown(h.inputs()[0], "Enter", { isComposing: true })
    assert.equal(h.titles().length, 3, "Enter picks a word while composing")
    keydown(h.inputs()[0], "Enter")
    assert.deepEqual(h.titles(), ["Pull sales", "", "Compare", "Order"])
    assert.equal(h.document.activeElement, h.inputs()[1])
    keydown(h.inputs()[1], "Enter")
    assert.equal(h.titles().length, 4, "Enter in an empty step adds nothing")
    keydown(h.inputs()[1], "Backspace")
    assert.deepEqual(h.titles(), ["Pull sales", "Compare", "Order"])
    assert.equal(h.document.activeElement, h.inputs()[0])
    keydown(h.inputs()[0], "Backspace")
    assert.equal(h.titles().length, 3, "Backspace deletes text first")

    for (const _ of [1, 2, 3]) h.inputs()[0].nextElementSibling.click()
    assert.deepEqual(h.titles(), ["Order"])
    assert.ok(h.inputs()[0].nextElementSibling.disabled)
    type(h.inputs()[0], "")
    keydown(h.inputs()[0], "Backspace")
    assert.equal(h.titles().length, 1)
  })
})

test("task_plan: the arrow keys move a step and say where it is", () => {
  editing((h) => {
    const grip = h.inputs()[0].previousElementSibling
    keydown(grip, "ArrowUp")
    assert.deepEqual(h.titles(), ["Pull sales", "Compare", "Order"])
    keydown(grip, "ArrowDown")
    assert.deepEqual(h.titles(), ["Compare", "Pull sales", "Order"])
    assert.equal(h.document.activeElement, grip)
    assert.equal(h.part("moved").textContent, "Pull sales 2/3")
    assert.equal(grip.getAttribute("aria-label"), "Move step 2: Pull sales")
    keydown(grip, "ArrowUp")
    assert.deepEqual(h.titles(), ["Pull sales", "Compare", "Order"])
  })
})

test("task_plan: a step is dragged to its place, and a small move is not a drag", () => {
  editing((h) => {
    const layout = () =>
      h.inputs().forEach((input, i) => {
        const row = input.closest("li")
        for (const [name, value] of [["offsetTop", i * 30], ["offsetHeight", 30]])
          Object.defineProperty(row, name, { configurable: true, value })
        row.getBoundingClientRect = () => ({ height: 30 })
      })
    const pointer = (target, name, clientY) => {
      const event = new h.window.MouseEvent(name, { bubbles: true, clientY })
      Object.defineProperty(event, "pointerId", { value: 1 })
      target.dispatchEvent(event)
    }
    const drag = (i, by, end = "pointerup") => {
      layout()
      const grip = h.inputs()[i].previousElementSibling
      grip.setPointerCapture = () => {}
      pointer(grip, "pointerdown", 0)
      pointer(grip, "pointermove", by)
      if (end) pointer(grip, end, by)
      return grip.closest("li")
    }
    assert.ok(!drag(0, 3, "").hasAttribute("data-dragging"))
    drag(0, 3)
    assert.deepEqual(h.titles(), ["Pull sales", "Compare", "Order"])
    const row = drag(0, 70)
    assert.deepEqual(h.titles(), ["Compare", "Order", "Pull sales"])
    assert.equal(row.style.translate, "")
    assert.ok(!row.hasAttribute("data-dragging"))
    drag(2, -500)
    assert.deepEqual(h.titles(), ["Pull sales", "Compare", "Order"])
  })
})

test("task_plan: Escape finishes; a plan that runs is not edited any more", () => {
  editing((h) => {
    const event = keydown(h.inputs()[0], "Escape")
    assert.ok(event.defaultPrevented)
    assert.equal(h.pushEvent.length, 1)
  })
  editing((h) => {
    h.el.dataset.state = "running"
    h.hook.updated()
    assert.ok(!h.el.hasAttribute("data-editing"))
  })
})

test("task_plan: a finished plan opens and stays open through a patch, until it starts over", () => {
  mount(hooks.LanternAgentTaskPlan, plan().replace("proposed", "done"), (h) => {
    const [open, fold] = ["open", "fold"].map((part) => h.el.querySelector(`[data-part=${part}]`))
    open.click()
    assert.equal(h.document.activeElement, fold)
    h.hook.updated()
    assert.ok(h.el.hasAttribute("data-open"))
    fold.click()
    assert.ok(!h.el.hasAttribute("data-open"))
    assert.equal(h.document.activeElement, open)
    open.click()
    h.el.dataset.state = "running"
    h.hook.updated()
    assert.ok(!h.el.hasAttribute("data-open"))
  })
})

test("tool_chips: a diff shows for a mouse, the focus and a tap, and says so", () => {
  // jsdom has no popover.
  let open = false
  const html = `<span><button aria-expanded="false">a.ex</button><div popover>+a</div></span>`
  const setup = (h) => {
    const [button, diff] = h.el.children
    const set = (state) => () => {
      open = state
      diff.dispatchEvent(Object.assign(new h.window.Event("toggle"), { newState: open ? "open" : "closed" }))
    }
    diff.matches = () => open
    diff.showPopover = set(true)
    diff.hidePopover = set(false)
    button.getBoundingClientRect = () => ({ left: 900, top: 700, bottom: 720 })
    Object.defineProperty(diff, "offsetWidth", { value: 300 })
    Object.defineProperty(diff, "offsetHeight", { value: 100 })
    return [button, diff]
  }
  Object.assign(globalThis, { innerWidth: 1000, innerHeight: 768 })
  mount(hooks.LanternAgentToolFile, html, (h) => {
    const [button, diff] = setup(h)
    const over = (name, pointerType) => h.el.dispatchEvent(Object.assign(new h.window.Event(name), { pointerType }))
    over("pointerenter", "touch")
    assert.ok(!open, "a finger that scrolls past opens nothing")
    over("pointerenter", "mouse")
    assert.ok(open)
    assert.equal(button.getAttribute("aria-expanded"), "true")
    assert.deepEqual([diff.style.left, diff.style.top], ["688px", "594px"], "inside the window, above the button")
    over("pointerleave", "mouse")
    assert.ok(!open)
    assert.equal(button.getAttribute("aria-expanded"), "false")
    button.focus()
    assert.ok(open)
    button.blur()
    assert.ok(!open)
    button.click()
    assert.ok(open)
  })
})

test("agent_screen: opens as a dialog; closes by its button or a click beside it", () => {
  const html = `<dialog role="group"><button data-part="close"></button><p>Picture</p><button data-part="open"></button></dialog>`
  mount(hooks.LanternAgentScreen, html, (h) => {
    const dialog = h.el
    dialog.showModal = () => (dialog.open = true)
    dialog.close = () => {
      dialog.open = false
      dialog.dispatchEvent(new h.window.Event("close"))
    }
    dialog.getBoundingClientRect = () => ({ left: 100, right: 300, top: 100, bottom: 300 })
    const [close, open] = dialog.querySelectorAll("button")
    const state = () => [dialog.open, dialog.getAttribute("role")]

    open.click()
    assert.deepEqual(state(), [true, "dialog"])
    h.fire(dialog.querySelector("p"), "click", { clientX: 0, clientY: 0 })
    h.fire(dialog, "click", { clientX: 200, clientY: 200 })
    assert.deepEqual(state(), [true, "dialog"], "a click inside leaves it open")
    h.fire(dialog, "click", { clientX: 50, clientY: 200 })
    assert.deepEqual(state(), [false, "group"])
    open.click()
    close.click()
    assert.deepEqual(state(), [false, "group"])
  })
})

test("agent_avatar: draws what is in view, faster while it works, and stops with the page", () => {
  const draws = []
  let frame = null
  let see = null
  globalThis.requestAnimationFrame = (fn) => ((frame = fn), 1)
  globalThis.IntersectionObserver = class {
    constructor(fn) { see = (isIntersecting) => fn([{ isIntersecting }]) }
    observe() {}
    disconnect() { see = null }
  }
  // Every call of WebGL does nothing, but the time and the seed are kept.
  const gl = new Proxy({}, {
    get: (_, name) =>
      name === "getUniformLocation" ? (_program, uniform) => uniform
      : name === "uniform1f" ? (uniform, value) => { if (uniform === "u_time") draws.push(value) }
      : name === "getProgramParameter" ? () => true
      : () => 0,
  })
  const html = `<span data-seed="2" data-state="idle" data-colors="${Array(15).fill(0.5).join(" ")}"><canvas></canvas></span>`
  const h = mountHook({ ...hooks.LanternAgentAvatar, mounted() {} }, html)
  h.window.matchMedia = () => ({ matches: false })
  h.window.HTMLCanvasElement.prototype.getContext = (kind) => (kind === "webgl" ? gl : { clearRect() {}, drawImage() {} })
  Object.defineProperty(h.el, "offsetWidth", { value: 44 })
  hooks.LanternAgentAvatar.mounted.call(h.hook)

  let now = 0
  const pass = (count) => {
    draws.length = 0
    for (let i = 0; i < count; i++) frame((now += 50))
    return draws.length > 1 ? draws.at(-1) - draws[0] : draws.length
  }
  pass(1)
  const idle = pass(11)
  assert.ok(Math.abs(idle - 0.5) < 1e-6, `half a second passed, not ${idle}`)
  assert.equal(h.el.firstElementChild.className, "drawn")
  h.el.dataset.state = "working"
  h.hook.updated()
  const working = pass(11)
  assert.ok(Math.abs(working - 1.6) < 1e-6, `faster, not ${working}`)

  see(false)
  assert.equal(pass(5), 0, "not drawn out of view")
  see(true)
  assert.ok(pass(5) > 0)

  h.window.matchMedia = () => ({ matches: true })
  h.hook.updated()
  assert.equal(pass(5), 1, "with reduced motion, once for each change")

  h.window.matchMedia = () => ({ matches: false })
  h.hook.updated()
  h.unmount()
  assert.equal(pass(2), 0, "still drawing after destroyed")
  assert.equal(see, null)
})
