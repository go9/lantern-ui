import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternEnvInput, readEnv } from "../../assets/js/hooks/env_input.js"

const read = (text) => {
  const { values, skipped } = readEnv(text)
  return [Object.fromEntries(values), skipped]
}

test("reads what a .env file holds, and says which lines it cannot read", () => {
  assert.deepEqual(read("A=1\n\n# note\r\nexport B = two words # why\nC= # empty\nA=2"), [{ A: "2", B: "two words", C: "" }, []])
  assert.deepEqual(read(`A="x # y" # z\nB='a\\n$b'\nC="1\\n2 \\"q\\""\nD=a#b\nE=#c`), [{ A: "x # y", B: "a\\n$b", C: '1\n2 "q"', D: "a#b", E: "#c" }, []])
  assert.deepEqual(read(`KEY="-----BEGIN\nabc=\n-----END"\nnope\nN=1\n2X=3`), [{ KEY: "-----BEGIN\nabc=\n-----END", N: "1" }, [4, 6]])
  assert.deepEqual(read(`A="open\nB=2`), [{ A: '"open', B: "2" }, []])
  assert.deepEqual(read("just words\n  "), [{}, [1]])
  const long = `A=${" x".repeat(20000)}`
  const start = Date.now()
  assert.equal(readEnv(long + "\n" + "b".repeat(50000)).skipped.length, 1)
  assert.ok(Date.now() - start < 500, "a long line is no trouble")
})

let ctx
afterEach(() => { ctx?.unmount(); ctx = null })
const mount = () => {
  ctx = mountHook(
    LanternEnvInput,
    `<div data-name="env" data-known='["PORT"]' data-paste-from="one" data-on-paste="show" data-found="Found: %{count}" data-skipped="Left out: line %{lines}" data-replaces="replaces">
      <textarea></textarea><div phx-update="ignore"><p role="status"></p><ul hidden></ul><div></div></div></div>`,
  )
  const { document, window, el } = ctx
  globalThis.requestAnimationFrame = (run) => run()
  const form = document.createElement("form")
  el.before(form)
  form.append(el)
  const one = Object.assign(document.createElement("input"), { id: "one" })
  document.body.append(one)
  // It looked for its form before the form was there.
  ctx.hook.destroyed()
  ctx.hook.liveSocket = { execJS: (_, js) => (ctx.ran = js) }
  ctx.hook.mounted()
  const fire = (target, type, extra = {}) => {
    const event = Object.assign(new window.Event(type, { bubbles: true, cancelable: true }), extra)
    target.dispatchEvent(event)
    return event
  }
  const type = (text) => { el.querySelector("textarea").value = text; fire(el.querySelector("textarea"), "input") }
  const paste = (target, text) => fire(target, "paste", { clipboardData: { getData: () => text } })
  const hidden = () => [...el.querySelectorAll("[type=hidden]")].map((i) => [i.name, i.value])
  return { el, form, one, fire, type, paste, hidden, status: () => el.querySelector("[role=status]").textContent }
}

test("shows the names, and gives the form the values only on submit", () => {
  const { el, form, fire, type, hidden, status } = mount()
  type("PORT=4000\nHOST=x\n???")
  assert.deepEqual([...el.querySelectorAll("li")].map((li) => li.textContent), ["PORT replaces", "HOST"])
  assert.equal(status(), "Found: 2. Left out: line 3")
  assert.deepEqual(hidden(), [])
  fire(form, "submit")
  assert.deepEqual(hidden(), [["env[PORT]", "4000"], ["env[HOST]", "x"]])
  type("")
  assert.deepEqual(hidden(), [], "the next change of the form does not send them")
  assert.equal(el.querySelector("ul").hidden, true)
  assert.equal(status(), "")
})

test("LanternUI.clear_field takes the values away too", () => {
  const { el, form, fire, type, hidden, status } = mount()
  el.querySelector("textarea").id = "env"
  type("A=1")
  fire(form, "submit")
  ctx.serverPush("lantern:clear-field", { id: "other" })
  assert.equal(status(), "Found: 1")
  ctx.serverPush("lantern:clear-field", { id: "env" })
  assert.deepEqual([el.querySelector("textarea").value, status(), hidden()], ["", "", []])
})

test("takes the lines that people paste into the field for one name", () => {
  const { el, one, paste } = mount()
  assert.equal(paste(one, "PORT").defaultPrevented, false, "one name stays there")
  assert.equal(paste(one, "A=1\nB=2").defaultPrevented, true)
  assert.equal(el.querySelector("textarea").value, "A=1\nB=2")
  assert.equal(ctx.ran, "show")
  assert.equal(ctx.document.activeElement, el.querySelector("textarea"))
  assert.equal(el.querySelectorAll("li").length, 2)
})
