import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks, mountHook } from "./helpers/dom.mjs"

function mount(config) {
  const ctx = mountHook(
    { ...hooks.LanternTheme, mounted() {} },
    `<div id="theme" phx-hook="LanternTheme" data-storage-key="t"></div>`
  )
  // jsdom has CSSStyleSheet but not document.adoptedStyleSheets.
  ctx.document.adoptedStyleSheets = []
  const previous = globalThis.CSSStyleSheet
  globalThis.CSSStyleSheet = ctx.window.CSSStyleSheet
  ctx.window.localStorage.setItem("t", JSON.stringify(config))
  const storage = globalThis.localStorage
  Object.defineProperty(globalThis, "localStorage", { value: ctx.window.localStorage, configurable: true, writable: true })
  hooks.LanternTheme.mounted.call(ctx.hook)
  return {
    ...ctx,
    set: (detail) => ctx.window.dispatchEvent(new ctx.window.CustomEvent("lantern:set-theme", { detail })),
    unmount() {
      ctx.unmount()
      globalThis.CSSStyleSheet = previous
      globalThis.localStorage = storage
    },
  }
}

test("overrides need no <style> element, so a strict CSP cannot block them", () => {
  const ctx = mount({ light: { primary: "red", surface_raised: "white" }, dark: { primary: "blue" }, radius: "4px" })
  assert.equal(ctx.document.querySelectorAll("style").length, 0)
  const [light, dark, media] = ctx.document.adoptedStyleSheets[0].cssRules
  assert.equal(light.style.getPropertyValue("--lantern-primary"), "red")
  assert.equal(light.style.getPropertyValue("--lantern-surface-raised"), "white")
  assert.equal(light.style.getPropertyValue("--lantern-radius"), "4px")
  assert.equal(dark.style.getPropertyValue("--lantern-primary"), "blue")
  assert.equal(media.cssRules[0].style.getPropertyValue("--lantern-primary"), "blue")

  ctx.set({ light: { primary: "green" } })
  assert.equal(ctx.document.adoptedStyleSheets.length, 1)
  ctx.set({ reset: true })
  assert.equal(ctx.document.adoptedStyleSheets.length, 0)
  ctx.unmount()
})

test("destroyed() removes the window listener", () => {
  const ctx = mount({ density: "compact" })
  ctx.hook.destroyed()
  ctx.set({ density: "comfortable" })
  assert.equal(ctx.document.documentElement.getAttribute("data-lantern-density"), "compact")
  ctx.unmount()
})

test("removing one of two themes keeps the overrides and the other one working", () => {
  const ctx = mount({ light: { primary: "red" } })
  const primary = () => ctx.document.adoptedStyleSheets[0].cssRules[0].style.getPropertyValue("--lantern-primary")
  const second = Object.create(ctx.hook)
  second.mounted = hooks.LanternTheme.mounted
  second.mounted()
  second.destroyed()
  assert.equal(primary(), "red")
  ctx.set({ light: { primary: "green" } })
  assert.equal(primary(), "green")
  assert.equal(ctx.document.adoptedStyleSheets.length, 1)
  ctx.unmount()
})

test("the preset follows a patch, and no preset leaves hand-set attributes alone", () => {
  const ctx = mount(null)
  const html = ctx.document.documentElement
  html.setAttribute("data-lantern-theme", "shadcn")
  ctx.hook.updated()
  assert.equal(html.getAttribute("data-lantern-theme"), "shadcn")

  ctx.el.dataset.preset = "shadcn-app"
  ctx.hook.updated()
  assert.equal(html.getAttribute("data-lantern-preset"), "app")

  delete ctx.el.dataset.preset
  ctx.hook.updated()
  assert.equal(html.hasAttribute("data-lantern-theme"), false)
  assert.equal(html.hasAttribute("data-lantern-preset"), false)
  ctx.unmount()
})

test("a removed theme takes its preset along, in a patch at once and in a navigation after it", () => {
  for (const navigates of [false, true]) {
    const ctx = mount(null)
    const html = ctx.document.documentElement
    ctx.el.dataset.preset = "shadcn-app"
    ctx.hook.updated()
    if (navigates) {
      ctx.hook.destroyed()
      assert.equal(html.getAttribute("data-lantern-theme"), "shadcn", "no flash while the next page loads")
      ctx.el.remove()
      ctx.window.dispatchEvent(new ctx.window.Event("phx:page-loading-stop"))
    } else {
      ctx.el.remove()
      ctx.hook.destroyed()
    }
    assert.equal(html.hasAttribute("data-lantern-theme"), false)
    assert.equal(html.hasAttribute("data-lantern-preset"), false)
    ctx.unmount()
  }
})

test("a theme on the next page keeps its preset", () => {
  const ctx = mount(null)
  ctx.el.dataset.preset = "shadcn"
  ctx.hook.updated()
  ctx.hook.destroyed()
  ctx.el.replaceWith(ctx.el.cloneNode(true))
  ctx.window.dispatchEvent(new ctx.window.Event("phx:page-loading-stop"))
  assert.equal(ctx.document.documentElement.getAttribute("data-lantern-theme"), "shadcn")
  ctx.unmount()
})
