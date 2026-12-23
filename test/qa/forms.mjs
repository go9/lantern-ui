// A form control behaves like the browser's own field in LiveView. Each check runs its steps on
// /forms and on /forms?plain, and after every step what is shown and what would be posted is equal.
// node test/qa/forms.mjs [name filter]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import assert from "node:assert/strict"
import puppeteer from "puppeteer-core"

import { watchNetwork } from "./idle.mjs"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
assert.equal((await fetch(`${BASE}/forms`)).status, 200)
// Until LiveView has the answer to every event, so a slow machine compares the same moments.
// It sends the change of a reset one frame later.
const settle = async (page) => {
  const pause = () => new Promise((resolve) => setTimeout(resolve, 50))
  await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done))))
  await pause()
  await page.waitForFunction(() => !document.querySelector("[data-phx-ref-src]"), { polling: 20 })
  await pause()
}

const NEW = { name: "Server", count: "7", bio: "new", note: "stored", amount: "2000", agree: "true", color: "#ff0000", shade: "#abc", none: "#00f", notify: "false", plan: "pro", volume: "70" }
const EDITED = { name: "Bob", count: "5", bio: "typed", note: "text", amount: "4500", agree: "true", color: "#00ff00", shade: "#eee", none: "#123456", notify: "false", plan: "max", volume: "31" }

// Plug keeps the last value of a repeated name, and all of a name that ends in [].
const state = (page, form) =>
  page.$eval(`#${form}`, (el) => {
    const posts = {}
    for (const [name, value] of new FormData(el)) {
      if (name.endsWith("[]")) (posts[name] ??= []).push(value)
      else posts[name.replace(/^\w+\[(\w+)\]$/, "$1")] = value
    }
    const shows = [...el.querySelectorAll("[name]:not([type=hidden])")].map((input) =>
      input.matches("[type=checkbox], [type=radio]") ? `${input.value} ${input.checked}` : input.value.replace(",", ""))
    return { posts, shows, focus: document.activeElement.name, saved: document.querySelector("#saved").textContent }
  })

const click = async (page, selector) => {
  await page.$eval(selector, (el) => el.click())
  await settle(page)
}
const type = async (page, selector, text) => {
  await page.$eval(selector, (el) => (el.focus(), el.select()))
  await page.keyboard.type(text)
}
async function edit(page, form) {
  for (const name of ["name", "count", "bio", "note", "amount", "color", "shade", "none"]) {
    await type(page, `#${form}_${name}`, EDITED[name])
    await settle(page)
  }
  for (const box of ["agree", "notify", "plan [value=max]"]) await page.$eval(`#${form}_${box}`, (el) => el.click())
  await page.focus(`#${form}_volume`)
  await page.keyboard.press("ArrowRight")
  await settle(page) // a reply finds the field focused on both pages, or on neither
  await page.evaluate(() => document.activeElement.blur())
  await settle(page)
}
async function reconnect(page) {
  const before = await page.$eval("#mount", (el) => el.textContent)
  await page.evaluate(() => window.liveSocket.disconnect(() => window.liveSocket.connect()))
  await page.waitForFunction((mount) => document.querySelector("#mount").textContent !== mount, {}, before)
  await settle(page)
}

// { check: [form, { step: what to do }] }. A step may return what the form has to post after it.
const checks = {}
for (const form of ["live", "lossy", "quiet"]) {
  checks[`${form}: edit, patch, new value, reset`] = [form, {
    start: () => {},
    edit: async (page) => (await edit(page, form), form === "lossy" ? undefined : EDITED),
    patch: (page) => click(page, "#tick"),
    server: async (page) => (await click(page, "#server"), NEW),
    "edit again": (page) => edit(page, form),
    reset: (page) => click(page, `#${form} [type=reset]`),
    "patch after reset": (page) => click(page, "#tick"),
  }]
  checks[`${form}: reconnect`] = [form, {
    edit: (page) => edit(page, form),
    reconnect,
    patch: (page) => click(page, "#tick"),
  }]
  checks[`${form}: submit, and the server empties the form`] = [form, {
    edit: (page) => edit(page, form),
    submit: (page) => click(page, `#${form} [type=submit]`),
  }]
  for (const name of ["name", "bio", "note", "amount", "color"]) {
    checks[`${form}: ${name} keeps focus and text in a patch`] = [form, {
      type: (page) => type(page, `#${form}_${name}`, EDITED[name]),
      patch: (page) => click(page, "#tick"),
      server: (page) => click(page, "#server"),
      blur: async (page) => (await page.evaluate(() => document.activeElement.blur()), settle(page)),
      "patch after blur": (page) => click(page, "#tick"),
    }]
  }
}
checks["quiet: untouched, a stored #fff and an empty colour submit"] = ["quiet", {
  submit: async (page) => {
    await click(page, "#quiet [type=submit]")
    assert.equal(await page.$eval("#saved", (el) => el.textContent), "1")
  },
}]
checks["rows without ids: a new first row"] = ["rows", {
  edit: async (page) => {
    await page.$eval("#rows div:nth-of-type(2) [type=checkbox], #rows > :nth-child(2) [type=checkbox]", (el) => el.click())
    await page.$$eval("#rows [type=range]", ([, el]) => {
      el.value = "60"
      el.dispatchEvent(new Event("input", { bubbles: true }))
    })
    await page.$$eval("#rows [type=text]", ([, el]) => (el.value = "typed"))
  },
  prepend: (page) => click(page, "#prepend"),
}]

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/chromium",
  headless: true,
  args: ["--no-sandbox"],
})
const errors = []
async function open(query) {
  const page = await browser.newPage()
  const idle = watchNetwork(page)
  page.setDefaultTimeout(10000)
  await page.emulateFocusedPage(true) // the pages share a window
  page.on("pageerror", (error) => errors.push(error.message))
  await page.goto(`${BASE}/forms${query}`)
  await page.waitForSelector(".phx-connected")
  await idle()
  return page
}

let failed = 0
async function check(name, run) {
  if (!name.includes(process.argv[2] || "")) return
  try {
    await run()
    assert.deepEqual(errors, [])
    console.log(`ok   ${name}`)
  } catch (error) {
    failed++
    console.log(`FAIL ${name}\n     ${error.message.split("\n").slice(0, 40).join("\n     ")}`)
  }
}
const compare = ([name, [form, steps]]) =>
  check(name, async () => {
    const [lantern, plain] = await Promise.all([open(""), open("?plain")])
    for (const [step, run] of Object.entries(steps)) {
      const [posts] = await Promise.all([run(lantern), run(plain)])
      const got = await state(lantern, form)
      assert.deepEqual(got, await state(plain, form), `${step}: Lantern (+) and the plain field (-)`)
      if (posts) assert.deepEqual(got.posts, posts, step)
    }
    await Promise.all([lantern.close(), plain.close()])
  })

// What Lantern adds to the browser's fields.
const extras = async () => {
  const page = await open("")
  const look = () =>
    page.evaluate(() => {
      const field = (id) => document.getElementById(id).closest(".lui-field")
      return {
        color: document.querySelector("#quiet_color").value,
        swatches: ["color", "shade", "none"].map((name) => field(`quiet_${name}`).querySelector("[type=color]").value),
        amount: document.querySelector("#quiet_amount").value,
        raw: new FormData(document.querySelector("#quiet")).getAll("quiet[amount]").at(-1),
        volume: field("quiet_volume").querySelector(".lui-slider-value").textContent,
        fill: document.querySelector("#quiet_volume").style.getPropertyValue("--lui-slider-pct"),
      }
    })
  const start = { color: "#112233", swatches: ["#112233", "#ffffff", "#000000"], amount: "1,000", raw: "1000", volume: "30", fill: "30%" }
  assert.deepEqual(await look(), start)
  await edit(page, "quiet")
  const edited = { color: "#00ff00", swatches: ["#00ff00", "#eeeeee", "#123456"], amount: "4,500", raw: "4500", volume: "31", fill: "31%" }
  assert.deepEqual(await look(), edited)
  await click(page, "#quiet [type=reset]")
  assert.deepEqual(await look(), start, "reset")
  await click(page, "#server")
  assert.deepEqual(await look(), { color: "#ff0000", swatches: ["#ff0000", "#aabbcc", "#0000ff"], amount: "2,000", raw: "2000", volume: "70", fill: "70%" }, "server")
  await page.$eval("#quiet_color", (el) => {
    const swatch = el.previousElementSibling
    swatch.value = "#ff8800"
    for (const type of ["input", "change"]) swatch.dispatchEvent(new Event(type, { bubbles: true }))
  })
  assert.equal((await look()).color, "#ff8800", "picked")
  await page.close()
}

const layout = async () => {
  const page = await open("")
  await page.setViewport({ width: 390, height: 800 })
  const got = await page.evaluate(() => {
    const box = (selector) => document.querySelector(selector).getBoundingClientRect()
    const layout = box("#layout")
    return {
      slider: box("#in-row").width > 100,
      rows: [1, 2, 3].map((n) => box(`#rows-${n}`).height),
      sticksOut: [...document.querySelectorAll("#layout *")]
        .filter((el) => el.getBoundingClientRect().right > layout.right + 1)
        .map((el) => el.outerHTML.slice(0, 80)),
    }
  })
  assert.deepEqual(got.sticksOut, [])
  assert.equal(got.slider, true)
  assert.ok(got.rows[0] < got.rows[1] && got.rows[1] < got.rows[2], `heights ${got.rows}`)
  await page.close()
}

// LiveView 1.1 throws on an event that comes from the form itself, so listen for errors too.
const selects = async () => {
  const page = await open("")
  const errors = []
  page.on("pageerror", (error) => errors.push(error.message))
  for (const id of ["in", "out"]) {
    await page.click(`#${id}`)
    await (await page.waitForSelector(`[id="select:${id}-select:option:b"], #${id}-select [data-part=item][data-value=b]`, { visible: true })).click()
    await settle(page)
  }
  assert.deepEqual(errors, [])
  assert.equal(await page.$eval("#picked", (el) => el.textContent), '[[["in"], "b", "a"], [["out"], "b", "b"]]')
  await page.close()
}

try {
  await (await open("")).close() // sets the session cookie that the other pages share
  await check("swatch, commas, slider number and fill follow the value", extras)
  await check("a control fits where it is put", layout)
  await check("a select sends one change, in its form and outside of it", selects)
  const queue = Object.entries(checks).filter(([name]) => name.includes(process.argv[2] || ""))
  const worker = async () => {
    for (let next; (next = queue.shift()); ) await compare(next)
  }
  await Promise.all([worker(), worker(), worker(), worker()])
} finally {
  await browser.close()
}
console.log(`${failed} failed`)
process.exit(failed ? 1 : 0)
