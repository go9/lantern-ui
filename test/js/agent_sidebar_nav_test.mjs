import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook, type } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const sidebar = (fn, before = () => {}, filter = "data-filter") => {
  // The hook reads the storage while it mounts.
  const store = {}
  before(store)
  const { localStorage, Event } = globalThis
  globalThis.localStorage = { getItem: (key) => store[key] ?? null, setItem: (key, value) => (store[key] = value) }
  const h = mountHook(
    hooks.LanternAgentSidebar,
    `<nav data-remember="s" ${filter}>
       <button data-part="collapse"></button><button data-part="expand"></button>
       <button data-part="search"></button><button data-part="fold" aria-expanded="false"></button>
       <form><input name="query"><button type="button" data-part="close"></button></form>
       <p role="status" data-text="No chats found"></p>
       <div class="lui-agent-sidebar-list"><span class="lui-agent-glide-mark"></span><ul>
         <li><a data-glide-row>Mint chip</a></li><li><a data-glide-row data-active>Sugar</a></li>
       </ul></div>
     </nav>`,
  )
  globalThis.Event = h.window.Event
  const part = (name) => h.el.querySelector(`[data-part="${name}"]`)
  const shown = () => [...h.el.querySelectorAll("li")].filter((li) => !li.hidden).map((li) => li.textContent)
  const status = () => h.el.querySelector('[role="status"]').textContent
  try {
    fn({ ...h, store, part, shown, status, field: h.el.querySelector("input") })
  } finally {
    h.unmount()
    Object.assign(globalThis, { localStorage, Event })
  }
}

test("it collapses, moves the focus and remembers it", () => {
  sidebar(({ el, part, store, document }) => {
    assert.equal(el.hasAttribute("data-collapsed"), false)
    part("collapse").click()
    assert.equal(el.hasAttribute("data-collapsed"), true)
    assert.equal(document.activeElement, part("expand"))
    assert.deepEqual(store, { "lantern:sidebar:s": "true" })
    part("expand").click()
    assert.equal(el.hasAttribute("data-collapsed"), false)
    assert.equal(document.activeElement, part("collapse"))
  })
  sidebar(
    ({ el }) => assert.equal(el.hasAttribute("data-collapsed"), true),
    (store) => (store["lantern:sidebar:s"] = "true"),
  )
})

test("search opens the list, filters it, and gives all back when it closes", () =>
  sidebar(({ el, field, part, shown, status, document }) => {
    let folds = 0
    part("fold").addEventListener("click", () => folds++)
    part("search").click()
    assert.equal(el.hasAttribute("data-searching"), true)
    assert.equal(document.activeElement, field)
    assert.equal(folds, 1, "a closed list opens")

    type(field, "MINT")
    assert.deepEqual(shown(), ["Mint chip"])
    type(field, "zz")
    assert.equal(status(), "No chats found")
    keydown(field, "Escape", { isComposing: true })
    keydown(field, "Escape", { keyCode: 229 })
    assert.equal(field.value, "zz")
    keydown(field, "Escape")
    assert.equal(el.hasAttribute("data-searching"), false)
    assert.equal(field.value, "")
    assert.equal(shown().length, 2)
    assert.equal(status(), "")
    assert.equal(document.activeElement, part("search"))
    assert.equal(keydown(part("search"), "Escape").defaultPrevented, false, "a dialog around it may close now")
  }))

test("a patch keeps the filter", () =>
  sidebar(({ hook, field, shown, document }) => {
    type(field, "mint")
    document.querySelector("ul").insertAdjacentHTML("beforeend", "<li><a data-glide-row>New</a></li>")
    hook.updated()
    assert.deepEqual(shown(), ["Mint chip"])
  }))

test("collapsing ends the search", () =>
  sidebar(({ el, field, part }) => {
    part("search").click()
    type(field, "mint")
    part("collapse").click()
    assert.equal(el.hasAttribute("data-searching"), false)
    assert.equal(field.value, "")
  }))

test("without data-filter the server filters", () =>
  sidebar(({ field, shown }) => {
    type(field, "zz")
    assert.equal(shown().length, 2)
  }, undefined, ""))
