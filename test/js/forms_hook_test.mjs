// The form control hooks. The rule they share (a value that changes on the server wins, until then
// the person's edit stays) also runs against LiveView itself, in test/qa/forms.mjs.
import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import * as forms from "../../assets/js/hooks/forms.js"
import { mountHook } from "./helpers/dom.mjs"

let mounted
const mount = (hook, html) => (mounted = mountHook(hook, `<form phx-change="x">${html}</form>`, { rootId: "c" }))
afterEach(() => mounted.unmount())

const change = `data-on-change="changed" data-on-change-client="picked"`
const SWITCH = `
  <div id="c" ${change}><label>
    <input type="hidden" name="on" value="false"><input type="checkbox" id="on" name="on" value="true">
  </label></div>`
const RADIO = `
  <fieldset id="c" ${change}><input type="hidden" name="plan" value="">
    ${["a", "b", "x"].map((v) => `<input type="radio" name="plan" value="${v}"${v === "a" ? " checked" : ""}>`).join("")}
  </fieldset>`
const SLIDER = `
  <div id="c" data-value-text="{value}%" ${change}>
    <output class="lui-slider-value">30%</output>
    <input type="hidden" name="volume" value="30"><input type="range" min="0" max="200" value="30">
  </div>`
const COLOR = `<label><input type="color" value="#000000"><input type="text" id="c" name="color" value=""></label>`

const $ = (selector) => mounted.document.querySelector(selector)
const posts = () => Object.fromEntries(new mounted.window.FormData($("form")))
// LiveView's part in a patch: the attributes change, and the live state follows them.
function patch(write) {
  mounted.hook.beforeUpdate()
  write()
  for (const input of mounted.document.querySelectorAll("input")) {
    if (input.type === "checkbox" || input.type === "radio") input.checked = input.defaultChecked
    else input.value = input.defaultValue
  }
  mounted.hook.updated()
}
const nothing = () => {}

test("LanternField: a patch keeps an edit, a new server value replaces it, reset goes back to it", () => {
  mount(forms.LanternField, `<input id="c" name="n" value="Ann">`)
  mounted.el.value = "Bob"
  mounted.el.dispatchEvent(new Event("input", { bubbles: true }))
  assert.ok(mounted.el.hasAttribute("data-edited"), "so that LiveView calls the hook")
  patch(nothing)
  assert.equal(mounted.el.value, "Bob")

  patch(() => mounted.el.setAttribute("value", "Server"))
  assert.equal(mounted.el.value, "Server")
  assert.ok(!mounted.el.hasAttribute("data-edited"))

  mounted.el.value = "Eve"
  $("form").reset()
  assert.equal(mounted.el.value, "Server")
})

test("LanternField: the server's answer to an edit, also a late one, is not where reset goes", () => {
  mount(forms.LanternField, `<input id="c" name="n" value="Ann">`)
  for (const value of ["B", "Bo"]) {
    mounted.el.value = value
    mounted.el.dispatchEvent(new Event("input", { bubbles: true }))
  }
  patch(() => mounted.el.setAttribute("value", "B"))
  patch(() => mounted.el.setAttribute("value", "Bo"))
  $("form").reset()
  assert.equal(mounted.el.value, "Ann")
})

for (const [hook, html, edit, server, after] of [
  ["LanternSwitch", SWITCH, () => $("#on").click(), () => $("#on").setAttribute("checked", ""), "true"],
  ["LanternRadio", RADIO, () => $("[value=b]").click(), () => {
    $("[value=a]").removeAttribute("checked")
    $("[value=x]").setAttribute("checked", "")
  }, "x"],
  ["LanternSlider", SLIDER, () => {
    $("[type=range]").value = "50"
    $("[type=range]").dispatchEvent(new Event("change", { bubbles: true }))
  }, () => mounted.document.querySelectorAll("div input").forEach((input) => input.setAttribute("value", "70")), "70"],
  ["LanternColor", COLOR, () => {
    mounted.el.value = "#00ff00"
    mounted.el.dispatchEvent(new Event("input", { bubbles: true }))
  }, () => mounted.el.setAttribute("value", "#ff0000"), "#ff0000"],
  ["LanternMoney", `<input id="c" name="n" value="1">`, () => {
    mounted.el.value = "4000"
    mounted.el.dispatchEvent(new Event("input", { bubbles: true }))
  }, () => mounted.el.setAttribute("value", "5"), "5"],
]) {
  test(`${hook}: an edit survives a patch, and a new server value replaces it`, () => {
    mount(forms[hook], html)
    const before = posts()
    edit()
    const edited = posts()
    assert.notDeepEqual(edited, before)
    patch(nothing)
    assert.deepEqual(posts(), edited)
    patch(server)
    assert.equal(Object.values(posts()).at(-1), after)
    if (hook === "LanternSlider") assert.equal($(".lui-slider-value").textContent, "70%")
    if (hook === "LanternColor") assert.equal($("[type=color]").value, "#ff0000")
  })
}

test("LanternSwitch: a click, a script and the server turn it, and each is told", () => {
  mount(forms.LanternSwitch, SWITCH)
  const picked = []
  mounted.el.addEventListener("picked", ({ detail }) => picked.push(detail))
  $("#on").click()
  mounted.el.dispatchEvent(new CustomEvent("lantern:switch:set-checked", { detail: { checked: false } }))
  mounted.serverPush("lantern:switch:set-checked", { id: "c", checked: true })
  mounted.serverPush("lantern:switch:set-checked", { id: "c", checked: true }) // it is on already
  mounted.serverPush("lantern:switch:set-checked", { id: "other", checked: false })
  assert.equal(new mounted.window.FormData($("form")).getAll("on").at(-1), "true")

  const told = [true, false, true].map((on) => ({ id: "c", checked: on, value: on }))
  assert.deepEqual(picked, told)
  assert.deepEqual(mounted.pushEvent, told.map((payload) => ({ event: "changed", payload })))
})

test("LanternRadio: a pick, a script and the server choose, and nothing can be chosen again", () => {
  mount(forms.LanternRadio, RADIO)
  $("[value=b]").click()
  assert.equal(posts().plan, "b")
  mounted.serverPush("lantern:radio:set-value", { id: "c", value: "x" })
  assert.equal(posts().plan, "x")
  mounted.el.dispatchEvent(new CustomEvent("lantern:radio:set-value", { detail: { value: null } }))
  assert.equal(posts().plan, "")
  assert.deepEqual(mounted.pushEvent.map(({ payload }) => payload.value), ["b", "x", null])
})

test("LanternRadio: while an option waits for its reply, the rest of the patch is not the answer", async () => {
  mount(forms.LanternRadio, RADIO)
  $("[value=x]").click()
  $("[value=x]").setAttribute("data-phx-ref-lock", "1")
  patch(() => $("[value=a]").removeAttribute("checked")) // LiveView leaves the locked one for later
  assert.equal(posts().plan, "x")

  $("[value=x]").setAttribute("checked", "")
  $("[value=x]").removeAttribute("data-phx-ref-lock")
  await Promise.resolve()
  assert.equal(posts().plan, "x")
  $("form").reset()
  assert.equal(posts().plan, "a")
})

test("LanternSlider: the form hears about a drag once, when it ends", () => {
  mount(forms.LanternSlider, SLIDER)
  const heard = []
  $("form").addEventListener("input", ({ target }) => heard.push(target.name))
  const range = $("[type=range]")
  for (const value of ["40", "50"]) {
    range.value = value
    range.dispatchEvent(new Event("input", { bubbles: true }))
  }
  assert.deepEqual(heard, [])
  assert.equal($(".lui-slider-value").textContent, "50%")
  assert.equal(range.getAttribute("aria-valuetext"), "50%")
  assert.equal(range.style.getPropertyValue("--lui-slider-pct"), "25%")

  range.dispatchEvent(new Event("change", { bubbles: true }))
  assert.deepEqual(heard, ["volume"])
  assert.equal(posts().volume, "50")
  assert.deepEqual(mounted.pushEvent, [{ event: "changed", payload: { id: "c", value: 50 } }])

  mounted.serverPush("lantern:slider:set-value", { id: "c", value: 60 })
  assert.equal(posts().volume, "60")
  $("form").reset()
  assert.equal(posts().volume, "30")
  assert.equal($(".lui-slider-value").textContent, "30%")
})

test("LanternColor: the text and the picker follow each other, and empty stays empty", () => {
  mount(forms.LanternColor, COLOR)
  const swatch = $("[type=color]")
  assert.equal(posts().color, "")
  swatch.value = "#ff8800"
  swatch.dispatchEvent(new Event("input", { bubbles: true }))
  assert.equal(posts().color, "#ff8800")

  mounted.el.value = "00FF00" // pasted without the #
  mounted.el.dispatchEvent(new Event("input", { bubbles: true }))
  assert.equal(posts().color, "#00FF00")
  assert.equal(swatch.value, "#00ff00")

  $("form").reset()
  assert.equal(posts().color, "")
  assert.equal(swatch.value, "#000000")
})
