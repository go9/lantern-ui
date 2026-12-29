// LanternSidebar: keyed disclosure persistence, row actions (pin) and the
// mobile drawer as a modal sheet. Real hook code against jsdom (see
// helpers/dom.mjs); matchMedia is the harness stub, i.e. a narrow screen.
import assert from "node:assert/strict"
import { test } from "node:test"

import { hooks, keydown, mountHook } from "./helpers/dom.mjs"

const SHELL = `
<div id="shell">
  <header class="lui-appbar">
    <button data-part="sidebar-toggle" aria-expanded="false">menu</button>
    <div class="lui-appbar-brand"><a href="/">Brand</a></div>
    <div class="lui-appbar-actions"><button id="account">Account</button></div>
  </header>
  <div class="lui-app-body">
    <div data-part="sidebar-scrim"></div>
    <aside data-part="sidebar" aria-label="Navigation">
      <button data-part="sidebar-close" aria-label="Close navigation">x</button>
      <div class="lui-app-sidebar-header">
        <button id="org" aria-expanded="false">Org</button>
      </div>
      <div class="lui-app-nav">
        <div class="lui-nav-group" id="pinned">
          <div class="lui-nav-sub" id="p-acme">
            <div class="lui-nav-row" data-part="nav-row">
              <a class="lui-nav-item" href="/acme" id="acme-link">Acme</a>
              <button data-part="nav-disclosure" aria-expanded="false" aria-controls="p-acme-subnav"
                data-storage-key="u1:o1:p-acme" data-default-expanded="false" id="acme-disclosure">v</button>
              <button data-part="nav-action" aria-pressed="true" id="acme-pin">pin</button>
            </div>
            <div id="p-acme-subnav" data-part="nav-subpanel"><a class="lui-nav-item" href="/acme/runs">Runs</a></div>
          </div>
          <div class="lui-nav-row" data-part="nav-row" id="p-beta">
            <a class="lui-nav-item" href="/beta">Beta</a>
            <button data-part="nav-action" aria-pressed="true" id="beta-pin">pin</button>
          </div>
          <div class="lui-nav-row" data-part="nav-row" id="p-gamma">
            <a class="lui-nav-item" href="/gamma">Gamma</a>
            <button data-part="nav-action" aria-pressed="true" id="gamma-pin">pin</button>
          </div>
        </div>
      </div>
    </aside>
    <main class="lui-app-main"><button id="page-button">Page</button></main>
  </div>
</div>`

const mount = () => mountHook(hooks.LanternSidebar, SHELL, { rootId: "shell" })

const $ = (m, sel) => m.document.querySelector(sel)
const click = (el) => el.dispatchEvent(new el.ownerDocument.defaultView.MouseEvent("click", { bubbles: true }))
const open = (m) => click($(m, "[data-part=sidebar-toggle]"))

// mountHook keeps a localStorage already on globalThis, so a test can hand the
// hook a store that is pre-filled, or one that throws (private mode, policy).
function withStorage(storage, fn) {
  const saved = globalThis.localStorage
  globalThis.localStorage = storage
  try {
    return fn()
  } finally {
    globalThis.localStorage = saved
  }
}

const memoryStorage = (entries = {}) => {
  const map = new Map(Object.entries(entries))
  return {
    getItem: (k) => (map.has(k) ? map.get(k) : null),
    setItem: (k, v) => map.set(k, String(v)),
    removeItem: (k) => map.delete(k),
    map,
  }
}

test("stored disclosure state is applied on mount; malformed values are ignored", () => {
  withStorage(memoryStorage({ "lui-nav:u1:o1:p-acme": "true" }), () => {
    const m = mount()
    assert.equal($(m, "#acme-disclosure").getAttribute("aria-expanded"), "true")
    assert.equal($(m, "#acme-disclosure").hasAttribute("data-expanded"), true)
    m.unmount()
  })
  withStorage(memoryStorage({ "lui-nav:u1:o1:p-acme": "{\"open\":1}" }), () => {
    const m = mount()
    assert.equal($(m, "#acme-disclosure").getAttribute("aria-expanded"), "false")
    assert.equal($(m, "#acme-disclosure").hasAttribute("data-expanded"), false)
    m.unmount()
  })
})

test("a stored open state survives a remount under the same key only", () => {
  const m = mount()
  const btn = $(m, "#acme-disclosure")
  click(btn)
  assert.equal(m.window.localStorage.getItem("lui-nav:u1:o1:p-acme"), "true", "click persists the next state")

  // Same storage, a fresh row rendered closed by the server: the stored choice wins.
  const fresh = btn.cloneNode(true)
  fresh.setAttribute("aria-expanded", "false")
  fresh.removeAttribute("data-expanded")
  btn.replaceWith(fresh)
  m.hook.updated()
  assert.equal(fresh.getAttribute("aria-expanded"), "true")
  assert.equal(fresh.hasAttribute("data-expanded"), true)

  // Another account/org composes another key: nothing leaks across.
  const other = fresh.cloneNode(true)
  other.setAttribute("data-storage-key", "u2:o1:p-acme")
  other.setAttribute("aria-expanded", "false")
  other.removeAttribute("data-expanded")
  fresh.replaceWith(other)
  m.hook.updated()
  assert.equal(other.getAttribute("aria-expanded"), "false")

  // Malformed stored value: ignored, server default stands.
  m.window.localStorage.setItem("lui-nav:u3:o1:p-acme", "yes")
  other.setAttribute("data-storage-key", "u3:o1:p-acme")
  m.hook.updated()
  assert.equal(other.getAttribute("aria-expanded"), "false")
  m.unmount()
})

test("a retained node whose key changes drops the previous key's state", () => {
  withStorage(memoryStorage({ "lui-nav:u1:o1:p-acme": "true", "lui-nav:u3:o1:p-acme": "false" }), () => {
    const m = mount()
    const btn = $(m, "#acme-disclosure")
    assert.equal(btn.getAttribute("aria-expanded"), "true", "u1 opened it")

    // LiveView patches the same node to another account's key; the hook's
    // sticky attributes survive the patch, so only the hook can reset them.
    btn.setAttribute("data-storage-key", "u2:o1:p-acme")
    m.hook.updated()
    assert.equal(btn.getAttribute("aria-expanded"), "false", "nothing stored for u2: server default")
    assert.equal(btn.hasAttribute("data-expanded"), false)

    // Back to a key with a stored state: that key's state, not u2's.
    btn.setAttribute("data-storage-key", "u1:o1:p-acme")
    m.hook.updated()
    assert.equal(btn.getAttribute("aria-expanded"), "true")
    btn.setAttribute("data-storage-key", "u3:o1:p-acme")
    m.hook.updated()
    assert.equal(btn.getAttribute("aria-expanded"), "false")
    m.unmount()
  })
})

test("closing a disclosure persists false, and the click leaves the drawer open", () => {
  const m = mountHook(hooks.LanternSidebar, SHELL.replace('data-default-expanded="false"', 'data-default-expanded="true"'), { rootId: "shell" })
  open(m)
  click($(m, "#acme-disclosure"))
  assert.equal(m.window.localStorage.getItem("lui-nav:u1:o1:p-acme"), "false")
  assert.equal(m.el.hasAttribute("data-nav-open"), true, "a disclosure is not a destination")
  m.unmount()
})

test("blocked storage never breaks the hook", () => {
  const blocked = {
    getItem() {
      throw new Error("SecurityError")
    },
    setItem() {
      throw new Error("SecurityError")
    },
  }
  withStorage(blocked, () => {
    const m = mount()
    click($(m, "#acme-disclosure"))
    open(m)
    assert.equal(m.el.hasAttribute("data-nav-open"), true, "the drawer still works")
    m.unmount()
  })
})

test("open drawer is a labelled modal: role, inert background, focus inside", () => {
  const m = mount()
  const toggle = $(m, "[data-part=sidebar-toggle]")
  toggle.focus()
  open(m)
  const aside = $(m, "aside")
  assert.equal(aside.getAttribute("role"), "dialog")
  assert.equal(aside.getAttribute("aria-modal"), "true")
  assert.equal(aside.getAttribute("aria-label"), "Navigation")
  assert.equal($(m, "main").hasAttribute("inert"), true)
  assert.equal($(m, ".lui-appbar-brand").hasAttribute("inert"), true)
  assert.equal($(m, ".lui-appbar-actions").hasAttribute("inert"), true)
  assert.equal(toggle.hasAttribute("inert"), false, "the hamburger still closes it on tap")
  assert.equal(toggle.getAttribute("aria-expanded"), "true")
  assert.equal(m.document.activeElement, $(m, "[data-part=sidebar-close]"), "focus enters")

  // A patch re-renders the root and strips hook attributes: they come back.
  aside.removeAttribute("role")
  $(m, "main").removeAttribute("inert")
  toggle.setAttribute("aria-expanded", "false")
  m.hook.updated()
  assert.equal(toggle.getAttribute("aria-expanded"), "true")
  assert.equal(aside.getAttribute("role"), "dialog")
  assert.equal($(m, "main").hasAttribute("inert"), true)
  m.unmount()
})

test("Tab wraps inside the drawer", () => {
  const m = mount()
  open(m)
  const items = [...$(m, "aside").querySelectorAll("a[href], button")]
  const last = items[items.length - 1]
  last.focus()
  const ev = keydown(last, "Tab")
  assert.equal(ev.defaultPrevented, true)
  assert.equal(m.document.activeElement, items[0])
  const back = keydown(items[0], "Tab", { shiftKey: true })
  assert.equal(back.defaultPrevented, true)
  assert.equal(m.document.activeElement, last)
  m.unmount()
})

test("close button, Escape and scrim close it, restore focus and release the background", () => {
  for (const close of [
    (m) => click($(m, "[data-part=sidebar-close]")),
    (m) => keydown($(m, "#acme-link"), "Escape"),
    (m) => click($(m, "[data-part=sidebar-scrim]")),
  ]) {
    const m = mount()
    const toggle = $(m, "[data-part=sidebar-toggle]")
    toggle.focus()
    open(m)
    close(m)
    assert.equal(m.el.hasAttribute("data-nav-open"), false)
    assert.equal($(m, "aside").hasAttribute("role"), false)
    assert.equal($(m, "aside").hasAttribute("aria-modal"), false)
    assert.equal($(m, "main").hasAttribute("inert"), false)
    assert.equal($(m, ".lui-appbar-brand").hasAttribute("inert"), false)
    assert.equal(m.document.activeElement, toggle, "focus restored to the hamburger")
    m.unmount()
  }
})

test("a destination link closes the drawer; a pin action keeps it open", () => {
  const m = mount()
  open(m)
  click($(m, "#beta-pin"))
  assert.equal(m.el.hasAttribute("data-nav-open"), true)
  $(m, "#acme-link").parentElement.insertAdjacentHTML("afterbegin", `<div data-part="trigger"><button class="lui-nav-item" id="switcher"></button></div>`)
  click($(m, "#switcher"))
  assert.equal(m.el.hasAttribute("data-nav-open"), true, "a switcher opens in the drawer")
  click($(m, "#acme-link"))
  assert.equal(m.el.hasAttribute("data-nav-open"), false)
  m.unmount()
})

test("Escape belongs to a menu open inside the drawer", () => {
  const m = mount()
  open(m)
  $(m, "#org").setAttribute("aria-expanded", "true")
  keydown($(m, "#org"), "Escape")
  assert.equal(m.el.hasAttribute("data-nav-open"), true, "the menu closes first")
  $(m, "#org").setAttribute("aria-expanded", "false")
  keydown($(m, "#org"), "Escape")
  assert.equal(m.el.hasAttribute("data-nav-open"), false)
  m.unmount()
})

test("an existing host inert is left alone on close", () => {
  const m = mount()
  $(m, ".lui-appbar-actions").setAttribute("inert", "")
  open(m)
  click($(m, "[data-part=sidebar-close]"))
  assert.equal($(m, ".lui-appbar-actions").hasAttribute("inert"), true)
  m.unmount()
})

test("destroy while open releases the background and leaves no Escape listener", () => {
  const m = mount()
  open(m)
  const main = $(m, "main")
  const aside = $(m, "aside")
  const doc = m.document
  m.hook.destroyed()
  assert.equal(main.hasAttribute("inert"), false)
  assert.equal(aside.hasAttribute("role"), false)
  // The destroyed hook no longer answers Escape.
  m.hook.navOpen = true
  m.el.setAttribute("data-nav-open", "")
  keydown(doc.body, "Escape")
  assert.equal(m.el.hasAttribute("data-nav-open"), true, "Escape listener was removed")
  m.el.removeAttribute("data-nav-open")
  m.hook.navOpen = false
  // A second mount on the same element (reconnect) works normally.
  m.hook.mounted()
  open(m)
  keydown(doc.body, "Escape")
  assert.equal(m.el.hasAttribute("data-nav-open"), false)
  m.hook.navOpen = false
  m.unmount()
})

test("unpinning a row moves focus to the pin now in its place", () => {
  const m = mount()
  const pin = $(m, "#beta-pin")
  pin.focus()
  click(pin)
  $(m, "#p-beta").remove() // the server patch drops the unpinned row
  assert.equal(m.document.activeElement, m.document.body)
  m.hook.updated()
  assert.equal(m.document.activeElement, $(m, "#gamma-pin"))
  m.unmount()
})

test("unpinning the last row falls back to the previous pin, then the group's first link", () => {
  const m = mount()
  const pin = $(m, "#gamma-pin")
  pin.focus()
  click(pin)
  $(m, "#p-gamma").remove()
  m.hook.updated()
  assert.equal(m.document.activeElement, $(m, "#beta-pin"))

  for (const id of ["#acme-pin", "#beta-pin"]) {
    const p = $(m, id)
    p.focus()
    click(p)
    p.closest(".lui-nav-row").querySelector("button[data-part=nav-action]").remove()
    m.hook.updated()
  }
  assert.equal(m.document.activeElement, $(m, "#acme-link"))
  m.unmount()
})

test("unpinning a row that stays (the current project) keeps focus on its button", () => {
  const m = mount()
  const pin = $(m, "#acme-pin")
  pin.focus()
  click(pin)
  pin.setAttribute("aria-pressed", "false")
  m.hook.updated()
  assert.equal(m.document.activeElement, pin)
  m.unmount()
})

test("focus recovery never steals focus the user already moved", () => {
  const m = mount()
  const pin = $(m, "#beta-pin")
  pin.focus()
  click(pin)
  $(m, "#page-button").focus()
  $(m, "#p-beta").remove()
  m.hook.updated()
  assert.equal(m.document.activeElement, $(m, "#page-button"))
  m.unmount()
})

test("a row the action only moved (reorder) gets its focus back", () => {
  const m = mount()
  const pin = $(m, "#acme-pin")
  pin.focus()
  click(pin)
  // A reorder detaches and re-inserts the node, which blurs it.
  const row = $(m, "#p-acme")
  row.parentElement.append(row)
  assert.equal(m.document.activeElement, m.document.body)
  m.hook.updated()
  assert.equal(m.document.activeElement, pin)
  m.unmount()
})

// ── folding the sidebar ─────────────────────────────────────────────────────

const FOLD = `
<div id="shell" data-default-collapsed="false">
  <aside data-part="sidebar">
    <a class="lui-nav-item" href="/a"><span class="lui-nav-item-label">Home</span></a>
    <button data-part="sidebar-collapse" aria-pressed="false" data-tooltip="Expand sidebar">fold</button>
  </aside>
</div>`

const folded = (m) => m.el.hasAttribute("data-collapsed")
const fold = (m) => $(m, "[data-part=sidebar-collapse]")

test("a kept choice is applied on mount without animating; a click animates and is kept", () => {
  const storage = memoryStorage({ "lui-sidebar:shell": "true" })
  withStorage(storage, () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    assert.equal(folded(m), true)
    assert.equal(fold(m).getAttribute("aria-pressed"), "true")
    assert.equal(m.el.hasAttribute("data-animate"), false)

    click(fold(m))
    assert.equal(folded(m), false)
    assert.equal(fold(m).getAttribute("aria-pressed"), "false")
    assert.equal(m.el.hasAttribute("data-animate"), true)
    assert.equal(storage.map.get("lui-sidebar:shell"), "false")
    m.unmount()
  })
})

test("a window from 769 to 1023px starts with the rail, until the person opens it", () => {
  const storage = memoryStorage()
  withStorage(storage, () => {
    const rail = { matches: true, addEventListener: (_, fn) => (rail.change = fn), removeEventListener() {} }
    const mount = () => {
      const m = mountHook({ ...hooks.LanternSidebar, mounted() {} }, FOLD, { rootId: "shell" })
      m.window.matchMedia = (query) => (query.includes("1023") ? rail : { matches: false, addEventListener() {}, removeEventListener() {} })
      hooks.LanternSidebar.mounted.call(m.hook)
      return m
    }
    const resize = (matches) => { rail.matches = matches; rail.change() }

    let m = mount()
    assert.equal(folded(m), true)
    assert.equal(storage.getItem("lui-sidebar:shell"), null, "the window chose, not the person")
    resize(false)
    assert.equal(folded(m), false)
    resize(true)
    assert.equal(folded(m), true)

    click(fold(m))
    assert.equal(folded(m), false)
    resize(false)
    resize(true)
    assert.equal(folded(m), false, "the person's choice stays")
    m.unmount()

    m = mount()
    assert.equal(folded(m), false, "also on the next visit")
    m.unmount()
  })
})

test("on a phone the drawer is never folded, whatever was chosen on a wider window", () => {
  withStorage(memoryStorage(), () => {
    // Answers like a browser of this width.
    let width = 390
    const lists = []
    const m = mountHook({ ...hooks.LanternSidebar, mounted() {} }, FOLD, { rootId: "shell" })
    m.window.matchMedia = (query) => {
      const [min = 0, max = Infinity] = ["min", "max"].map((edge) => query.match(`${edge}-width: (\\d+)`)?.[1])
      const list = { get matches() { return width >= min && width <= max }, addEventListener: (_, fn) => (list.change = fn), removeEventListener() {} }
      lists.push(list)
      return list
    }
    hooks.LanternSidebar.mounted.call(m.hook)
    const resize = (to) => { width = to; lists.forEach((list) => list.change?.()) }

    assert.equal(folded(m), false, "390px without a choice")
    resize(951)
    assert.equal(folded(m), true)
    resize(1440)
    click(fold(m))
    assert.equal(folded(m), true)
    resize(390)
    assert.equal(folded(m), false, "390px after folding it on a wide window")
    m.el.setAttribute("data-collapsed", "")
    m.hook.updated()
    assert.equal(folded(m), false, "a patch does not fold it")
    resize(1440)
    assert.equal(folded(m), true, "the choice is kept")
    m.unmount()
  })
})

test("a patch keeps the person's choice", () => {
  withStorage(memoryStorage(), () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    click(fold(m))
    // The server never heard of the click: its patch drops both attributes.
    m.el.removeAttribute("data-collapsed")
    fold(m).setAttribute("aria-pressed", "false")
    m.hook.updated()
    assert.equal(folded(m), true)
    assert.equal(fold(m).getAttribute("aria-pressed"), "true")
    m.unmount()
  })
})

test("the toggle key folds with Cmd or Ctrl, and opens the drawer on a phone", () => {
  withStorage(memoryStorage(), () => {
    const m = mountHook(hooks.LanternSidebar, FOLD.replace('id="shell"', 'id="shell" data-toggle-key="b"'), { rootId: "shell" })
    const press = (init) => m.document.dispatchEvent(new m.window.KeyboardEvent("keydown", { key: "b", bubbles: true, cancelable: true, ...init }))
    m.hook.mq = { matches: true }
    press({})
    press({ metaKey: true, shiftKey: true })
    assert.equal(folded(m), false)
    press({ metaKey: true })
    assert.equal(folded(m), true)
    press({ ctrlKey: true })
    assert.equal(folded(m), false)
    m.hook.mq = { matches: false }
    const nav = []
    m.hook.setNav = (open) => nav.push(open)
    press({ metaKey: true })
    assert.deepEqual([folded(m), nav], [false, [true]])
    delete m.hook.setNav
    m.unmount()
  })
})

test("folding works when storage is blocked", () => {
  withStorage({ getItem() { throw new Error("blocked") }, setItem() { throw new Error("blocked") } }, () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    click(fold(m))
    m.hook.updated()
    assert.equal(folded(m), true)
    m.unmount()
  })
})

test("another `collapsed` from the server wins over the person's choice", () => {
  withStorage(memoryStorage(), () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    click(fold(m))
    click(fold(m))
    m.el.dataset.defaultCollapsed = "true"
    m.hook.updated()
    assert.equal(folded(m), true)
    click(fold(m))
    m.hook.updated()
    assert.equal(folded(m), false)
    m.unmount()
  })
})

test("what the server folds is not kept as the person's choice", () => {
  const storage = memoryStorage()
  withStorage(storage, () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    m.el.dataset.defaultCollapsed = "true"
    m.hook.updated()
    assert.equal(folded(m), true)
    assert.equal(storage.getItem("lui-sidebar:shell"), null)
    click(fold(m))
    assert.equal(storage.getItem("lui-sidebar:shell"), "false")
    m.unmount()
  })
})

test("without the button a kept choice is ignored", () => {
  withStorage(memoryStorage({ "lui-sidebar:shell": "true" }), () => {
    const m = mountHook(hooks.LanternSidebar, FOLD.replace('data-part="sidebar-collapse"', ""), { rootId: "shell" })
    assert.equal(folded(m), false)
    m.hook.updated()
    assert.equal(folded(m), false)
    m.unmount()
  })
})

test("an open sidebar shows a tooltip only for a label that is cut off", () => {
  withStorage(memoryStorage(), () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    const item = $(m, ".lui-nav-item")
    const label = $(m, ".lui-nav-item-label")
    const hover = () => item.dispatchEvent(new m.window.MouseEvent("pointerover", { bubbles: true }))
    const tip = () => m.document.querySelector(".lui-sidebar-tooltip")

    hover()
    assert.equal(tip(), null)

    Object.defineProperty(label, "scrollWidth", { value: 300 })
    Object.defineProperty(label, "clientWidth", { value: 100 })
    hover()
    assert.equal(tip().textContent, "Home")
    m.unmount()
  })
})

test("on the rail every item names itself and the button says what it will do", () => {
  withStorage(memoryStorage({ "lui-sidebar:shell": "true" }), () => {
    const m = mountHook(hooks.LanternSidebar, FOLD, { rootId: "shell" })
    for (const [selector, text] of [[".lui-nav-item", "Home"], ["[data-part=sidebar-collapse]", "Expand sidebar"]]) {
      $(m, selector).dispatchEvent(new m.window.MouseEvent("pointerover", { bubbles: true }))
      assert.equal(m.document.querySelector(".lui-sidebar-tooltip").textContent, text)
    }
    m.unmount()
  })
})

// The inline script in app_shell, run as a browser runs it: before first paint.
test("the restore script applies a kept choice as the page is parsed", async () => {
  const { readFile } = await import("node:fs/promises")
  const { JSDOM } = await import("jsdom")
  const source = await readFile(new URL("../../lib/lantern_ui/components/layout.ex", import.meta.url), "utf8")
  const [[, script]] = source.matchAll(/phx-no-format>(.*?)<\/script>/g)

  const run = (stored, attr = "", width = 1440) => {
    const dom = new JSDOM(`<div id="shell" ${attr}><script>${script}</script></div>`, {
      url: "https://lantern.test/",
      runScripts: "dangerously",
      beforeParse: (window) => {
        window.innerWidth = width
        if (stored !== null) window.localStorage.setItem("lui-sidebar:shell", stored)
      },
    })
    return dom.window.document.getElementById("shell").hasAttribute("data-collapsed")
  }

  assert.equal(run("true"), true)
  assert.equal(run("false", "data-collapsed"), false)
  assert.equal(run(null, "data-collapsed"), true)
  assert.equal(run(null), false)
  assert.equal(run(null, "", 820), true)
  assert.equal(run("false", "", 820), false)
  assert.equal(run(null, "", 390), false)
  assert.equal(run("true", "", 390), false)
  assert.equal(run(null, "data-collapsed", 390), false)
})

// ── the next page ───────────────────────────────────────────────────────────

const GROUPS = (open, active, badge = "") => `
<div id="shell">
  <aside data-part="sidebar"><div class="lui-app-nav">
    ${["Forms", "Dates", "Charts"].map((name) => `
      <button class="lui-nav-item" data-part="nav-disclosure" aria-expanded="${name === open}"
        data-default-expanded="${name === open}"><span class="lui-nav-item-label">${name}</span>${badge}</button>
      <a class="lui-nav-item ${name === active ? "lui-nav-item-active" : ""}" href="/${name}">${name}</a>`).join("")}
  </div></aside>
</div>`

const openGroups = (m) =>
  [...m.el.querySelectorAll('[data-part="nav-disclosure"][aria-expanded="true"]')].map((b) => b.querySelector(".lui-nav-item-label").textContent)

// A live navigation: the old shell goes, a new one comes, the tab's storage stays.
function navigate(pages) {
  const saved = globalThis.sessionStorage
  const session = memoryStorage()
  for (const { html, before, act } of pages) {
    const m = mountHook({ ...hooks.LanternSidebar, mounted() {} }, html, { rootId: "shell" })
    globalThis.sessionStorage = session
    before?.(m)
    hooks.LanternSidebar.mounted.call(m.hook)
    act(m)
    m.unmount()
  }
  globalThis.sessionStorage = saved
}

test("open groups and the scroll position are there on the next page", () => {
  navigate([
    {
      html: GROUPS("Forms"),
      act(m) {
        const charts = m.el.querySelectorAll("[data-part=nav-disclosure]")[2]
        click(charts)
        $(m, ".lui-app-nav").scrollTop = 700
      },
    },
    {
      html: GROUPS("Dates"),
      act(m) {
        assert.deepEqual(openGroups(m), ["Forms", "Dates", "Charts"])
        assert.equal($(m, ".lui-app-nav").scrollTop, 700)
      },
    },
  ])
})

test("a group whose badge changes is the same group on the next page", () => {
  const badge = (n) => `<span class="lui-nav-item-badge">${n}</span>`
  navigate([
    { html: GROUPS("", "", badge(3)), act: (m) => click($(m, "[data-part=nav-disclosure]")) },
    { html: GROUPS("", "", badge(4)), act: (m) => assert.deepEqual(openGroups(m), ["Forms"]) },
  ])
})

test("a closed group stays closed on the next page, until the server opens it", () => {
  navigate([
    { html: GROUPS("Forms"), act: (m) => click($(m, "[data-part=nav-disclosure]")) },
    { html: GROUPS("Dates"), act: (m) => assert.deepEqual(openGroups(m), ["Dates"]) },
    { html: GROUPS("Forms"), act: (m) => assert.deepEqual(openGroups(m), ["Forms", "Dates"]) },
  ])
})

test("in a patch another `expanded` wins, the same one keeps what the person did", () => {
  const m = mountHook(hooks.LanternSidebar, GROUPS(), { rootId: "shell" })
  const [forms, dates] = m.el.querySelectorAll("[data-part=nav-disclosure]")
  for (const button of [forms, dates]) {
    click(button)
    button.setAttribute("aria-expanded", "true") // what the button's own phx-click does
  }
  m.hook.updated()
  assert.deepEqual(openGroups(m), ["Forms", "Dates"])

  forms.dataset.defaultExpanded = "true"
  m.hook.updated()
  forms.dataset.defaultExpanded = "false"
  m.hook.updated()
  assert.deepEqual(openGroups(m), ["Dates"])
  m.unmount()
})

test("the current page's item is scrolled into view, and only when it changes", () => {
  const rect = (top, height) => () => ({ top, bottom: top + height, height })
  navigate([
    {
      html: GROUPS("Forms", "Charts"),
      before(m) {
        $(m, ".lui-app-nav").getBoundingClientRect = rect(0, 400)
        $(m, ".lui-nav-item-active").getBoundingClientRect = rect(900, 30)
      },
      act(m) {
        const nav = $(m, ".lui-app-nav")
        assert.equal(nav.scrollTop, 715, "in the middle")
        nav.scrollTop = 0
        m.hook.updated()
        assert.equal(nav.scrollTop, 0, "a patch leaves it where the person put it")
      },
    },
  ])
})

// A full page load paints before the hook is there.
test("the inline script puts back groups and scroll, and shows the current item, before the first paint", async () => {
  const { readFile } = await import("node:fs/promises")
  const { JSDOM } = await import("jsdom")
  const source = await readFile(new URL("../../lib/lantern_ui/components/layout.ex", import.meta.url), "utf8")
  const [, [, script]] = source.matchAll(/phx-no-format>(.*?)<\/script>/g)

  // The list is 100px high; the current item is `at` px down in it.
  const run = (page, at, { open, active } = {}) => {
    const dom = new JSDOM(`<div class="lui-app" id="shell">${GROUPS(open, active).replace("</div></aside>", `</div><script>${script}</script></aside>`).replace('<div id="shell">', "<div>")}</div>`, {
      runScripts: "dangerously",
      url: "https://lantern.test/",
      beforeParse(window) {
        if (page) window.sessionStorage.setItem("lui-sidebar-page:shell", JSON.stringify(page))
        window.Element.prototype.getBoundingClientRect = function () {
          if (!this.matches(".lui-nav-item")) return { top: 0, bottom: 100, height: 100 }
          const top = at - this.closest(".lui-app-nav").scrollTop
          return { top, bottom: top + 20, height: 20 }
        }
      },
    })
    const el = dom.window.document.getElementById("shell")
    return [el.querySelector(".lui-app-nav").scrollTop, openGroups({ el }).join()]
  }

  const kept = { top: 30, open: { "0:Forms": [false, true], "2:Charts": [true, false] } }
  assert.deepEqual(run(null, 0), [0, ""])
  assert.deepEqual(run(kept, 50, { active: "Dates" }), [30, "Forms"], "in view: the list stays")
  assert.deepEqual(run(kept, 400, { active: "Dates" }), [360, "Forms"], "out of view: it is centred")
  assert.deepEqual(run(kept, 50, { open: "Charts" }), [30, "Forms"], "closed by the person: stays closed")
  assert.deepEqual(run(kept, 50, { open: "Dates" }), [30, "Forms,Dates"], "opened by the server")
})

test("scrolling between the first paint and the connection is kept", () => {
  const nav = (m) => $(m, ".lui-app-nav")
  navigate([
    { html: GROUPS(), act: (m) => (nav(m).scrollTop = 30) },
    { html: GROUPS(), before: (m) => (nav(m).top = 80), act: (m) => assert.equal(nav(m).scrollTop, 80) },
  ])
})

test("a phone that unfolds keeps what was at the top, also when its column is hidden there", async () => {
  const m = mount()
  const win = m.document.defaultView
  const main = $(m, "main")
  main.innerHTML = `<p id="above">1</p><p id="row"><span id="cell">2</span></p>`
  const box = { above: [-50, 0], row: [0, 60], cell: [0, 60] }
  for (const [id, [top, bottom]] of Object.entries(box)) $(m, `#${id}`).getBoundingClientRect = () => ({ top, bottom })
  let hidden = false
  $(m, "#cell").getClientRects = () => (hidden ? [] : [1])
  $(m, "#row").getClientRects = () => [1]
  const seen = []
  win.HTMLElement.prototype.scrollIntoView = function () { seen.push(this.id) }
  win.scrollBy = () => {}
  const resize = (width) => {
    Object.defineProperty(m.document.documentElement, "clientWidth", { value: width, configurable: true })
    win.dispatchEvent(new win.Event("resize"))
  }
  resize(400)
  assert.deepEqual(seen, [], "nobody has scrolled")

  await new Promise((r) => setTimeout(r, 420))
  main.scrollTop = 50
  main.dispatchEvent(new win.Event("scroll"))
  await new Promise((r) => setTimeout(r, 120))
  resize(400)
  assert.deepEqual(seen, [], "the keyboard changes only the height")
  resize(669)
  hidden = true
  resize(951)
  assert.deepEqual(seen, ["cell", "row"])
  // The window moves things once more while it settles, and that is not where people scrolled to.
  main.scrollTop = 0
  main.dispatchEvent(new win.Event("scroll"))
  await new Promise((r) => setTimeout(r, 420))
  assert.deepEqual(seen, ["cell", "row", "row"])
  m.unmount()
})

// Two bars: the menu, and the chats. The first is the strip while the shell is collapsed.
const BARS = `
<div id="shell" data-bars data-toggle-key="b">
  <button data-part="sidebar-toggle" aria-expanded="false">menu</button>
  <div class="lui-app-bars" data-part="sidebar" role="group">
    <aside class="lui-app-sidebar">
      <button data-part="sidebar-close">x</button>
      <button data-part="sidebar-collapse" id="to-menu" data-tooltip="Open navigation">m</button>
      <div class="lui-app-nav"><a class="lui-nav-item" id="home"><span class="lui-nav-item-label">Home</span></a></div>
    </aside>
    <aside class="lui-app-second" data-part="second-sidebar">
      <button data-part="sidebar-collapse" id="to-chats" data-tooltip="Open chats">c</button>
      <div class="lui-chat-list">
        <form><button type="reset" id="close">x</button></form>
        <button class="lui-chat-list-new" id="new">New</button>
        <div class="lui-chat-list-body">
          <a class="lui-nav-item" id="chat"><span class="lui-nav-item-label">Beta</span><span class="lui-nav-item-subtitle">needs you</span></a>
          <button data-part="nav-disclosure" id="arrow" aria-expanded="false" data-storage-key="workers">v</button>
          <button class="lui-nav-item lui-chat-list-more" id="more">Show all</button>
        </div>
      </div>
    </aside>
  </div>
</div>`

// jsdom has no layout, so say which elements the CSS shows: what is only on a strip, by the state.
function bars(fn, storage = memoryStorage()) {
  withStorage(storage, () => {
    const m = mountHook(hooks.LanternSidebar, BARS, { rootId: "shell" })
    $(m, "#to-menu").getClientRects = () => (folded(m) ? [1] : [])
    $(m, "#to-chats").getClientRects = () => (folded(m) ? [] : [1])
    fn(m, storage)
    m.unmount()
  })
}

test("two bars: the button swaps them, the focus goes to the other one, and the choice is kept", () => {
  bars((m, storage) => {
    $(m, "#to-chats").focus()
    click($(m, "#to-chats"))
    assert.equal(folded(m), true)
    assert.equal(m.document.activeElement.id, "to-menu")
    assert.equal(storage.getItem("lui-sidebar:shell"), "true")

    click($(m, "#to-menu"))
    assert.equal(folded(m), false)
    assert.equal(m.document.activeElement.id, "to-chats")
    assert.equal($(m, "#to-chats").hasAttribute("aria-pressed"), false)
  })
  bars((m) => assert.equal(folded(m), true, "on the next page"), memoryStorage({ "lui-sidebar:shell": "true" }))
})

test("two bars: the tooltips are on the bar that is a strip, with the state of a chat", () => {
  bars((m) => {
    const tip = (id) => {
      m.document.querySelector(".lui-sidebar-tooltip")?.remove()
      $(m, id).dispatchEvent(new m.window.MouseEvent("pointerover", { bubbles: true }))
      return m.document.querySelector(".lui-sidebar-tooltip")
    }
    assert.equal(tip("#home"), null)
    assert.equal(tip("#chat").innerHTML, "Beta<small>needs you</small>")
    click($(m, "#to-chats"))
    assert.equal(tip("#home").textContent, "Home")
    assert.equal(tip("#chat"), null)
  })
})

test("two bars: a search ends when the chats become a strip, and not before", () => {
  bars((m) => {
    let closed = 0
    $(m, "#close").addEventListener("click", () => closed++)
    $(m, ".lui-chat-list").setAttribute("data-searching", "")
    click($(m, "#to-chats"))
    assert.equal(closed, 0)
    click($(m, "#to-menu"))
    assert.equal(closed, 1)
  })
})

test("two bars: an arrow in the open bar is kept, while the other is the strip", () => {
  bars((m, storage) => {
    click($(m, "#to-chats"))
    click($(m, "#arrow"))
    assert.equal(folded(m), true, "it does not swap the bars")
    assert.equal(storage.getItem("lui-nav:workers"), "true")
  })
})

test("two bars: both scroll positions are there on the next page", () => {
  withStorage(memoryStorage(), () => {
    navigate([
      { html: BARS, act: (m) => { $(m, ".lui-app-nav").scrollTop = 40; $(m, ".lui-chat-list-body").scrollTop = 300 } },
      { html: BARS, act: (m) => assert.deepEqual([$(m, ".lui-app-nav").scrollTop, $(m, ".lui-chat-list-body").scrollTop], [40, 300]) },
    ])
  })
})

test("two bars on a phone: a chat and the new one close the menu, Show all does not", () => {
  bars((m) => {
    const shown = () => m.el.hasAttribute("data-nav-open")
    for (const [id, stays] of [["#more", true], ["#chat", false], ["#new", false]]) {
      m.hook.setNav(true)
      assert.equal($(m, ".lui-app-bars").getAttribute("role"), "dialog")
      click($(m, id))
      assert.equal(shown(), stays, id)
    }
    assert.equal($(m, ".lui-app-bars").getAttribute("role"), "group", "its name needs a role")
  })
})
