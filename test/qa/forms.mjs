// The one rule of every form control, in a real browser: a value that changes on the server wins,
// and until then what the person did stays. node test/qa/forms.mjs [name filter]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import assert from "node:assert/strict"
import puppeteer from "puppeteer-core"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
assert.equal((await fetch(`${BASE}/forms`)).status, 200)
const checks = []
const check = (name, run) => checks.push({ name, run })
const settle = (ms = 250) => new Promise((resolve) => setTimeout(resolve, ms))

const OLD = { name: "Ann", count: "1", bio: "old", amount: "1000", agree: "false", color: "#112233", notify: "true", plan: "basic", volume: "30" }
const NEW = { name: "Server", count: "7", bio: "new", amount: "2000", agree: "true", color: "#ff0000", notify: "false", plan: "pro", volume: "70" }
const EDITED = { name: "Bob", count: "5", bio: "typed", amount: "4500", agree: "true", color: "#00ff00", notify: "false", plan: "max", volume: "31" }

// What the form would post; Plug keeps the last value of a repeated name.
const posts = (page, form) =>
  page.$eval(`#${form}`, (el) => Object.fromEntries([...new FormData(el)].map(([k, v]) => [k.replace(/^\w+\[(\w+)\]$/, "$1"), v])))

// What the person sees, which has to be the same thing.
const shows = (page, form) =>
  page.evaluate((form) => {
    const el = (name) => document.getElementById(`${form}_${name}`)
    const field = (name) => el(name).closest(".lui-field, .lui-switch-field")
    return {
      name: el("name").value,
      count: el("count").value,
      bio: el("bio").value,
      amount: el("amount").value.replace(",", ""),
      agree: String(el("agree").checked),
      color: field("color").querySelector("[type=color]").value,
      notify: String(el("notify").checked),
      plan: document.querySelector(`#${form}_plan input:checked`)?.value,
      volume: el("volume").value,
    }
  }, form)

const expect = async (page, form, wanted, when) => {
  assert.deepEqual(await posts(page, form), wanted, `${when}: posts`)
  assert.deepEqual(await shows(page, form), wanted, `${when}: shows`)
}

const fill = async (page, selector, text) => {
  await page.$eval(selector, (el) => (el.focus(), el.select()))
  await page.keyboard.type(text)
}
async function edit(page, form) {
  await fill(page, `#${form}_name`, "Bob")
  await fill(page, `#${form}_count`, "5")
  await fill(page, `#${form}_bio`, "typed")
  await fill(page, `#${form}_amount`, "4500")
  await page.click(`#${form}_agree`)
  await page.$eval(`#${form}_color`, (el) => {
    const swatch = el.closest(".lui-field").querySelector("[type=color]")
    swatch.value = "#00ff00"
    swatch.dispatchEvent(new Event("input", { bubbles: true }))
  })
  await page.click(`label.lui-switch:has(#${form}_notify)`)
  await page.$eval(`#${form}_plan [value=max]`, (el) => el.click())
  await page.focus(`#${form}_volume`)
  await page.keyboard.press("ArrowRight")
  await page.evaluate(() => document.activeElement.blur())
  await settle()
}
const click = async (page, selector) => {
  await page.$eval(selector, (el) => el.click())
  await settle()
}
async function reconnect(page) {
  const before = await page.$eval("#mount", (el) => el.textContent)
  await page.evaluate(() => window.liveSocket.disconnect(() => window.liveSocket.connect()))
  await page.waitForFunction((mount) => document.querySelector("#mount").textContent !== mount, {}, before)
  await settle()
}

for (const form of ["live", "quiet"]) {
  check(`${form}: edits survive a patch and a socket drop`, async (page) => {
    await edit(page, form)
    await expect(page, form, EDITED, "edited")
    await click(page, "#tick")
    await expect(page, form, EDITED, "after a patch")
    await reconnect(page)
    await expect(page, form, EDITED, "after a reconnect")
    await click(page, "#tick")
    await expect(page, form, EDITED, "after a patch that follows it")
  })

  check(`${form}: a new value from the server wins, edited or not, and says nothing back`, async (page) => {
    await click(page, "#server")
    await expect(page, form, NEW, "untouched")
    assert.equal(await page.$eval("#changes", (el) => el.textContent), "0")
  })

  check(`${form}: a new value from the server wins over an edit`, async (page) => {
    await edit(page, form)
    await click(page, "#server")
    await expect(page, form, NEW, "edited")
    // Except where it is the edit that was just sent: that is an answer, and reset undoes it.
    const base = form === "live" ? { ...NEW, agree: "false", notify: "true" } : NEW
    await click(page, `#${form} [type=reset]`)
    await expect(page, form, base, "reset goes back to the server's value")
  })

  check(`${form}: reset undoes every edit`, async (page) => {
    await edit(page, form)
    await click(page, "#tick")
    await click(page, `#${form} [type=reset]`)
    await expect(page, form, OLD, "reset")
    await click(page, "#tick")
    await expect(page, form, OLD, "and stays")
  })
}

check("quiet: reset after a save goes back to what was saved", async (page) => {
  await edit(page, "quiet")
  await click(page, "#quiet [type=submit]")
  assert.equal(await page.$eval("#saved", (el) => el.textContent), "yes")
  await expect(page, "quiet", EDITED, "saved")
  await fill(page, "#quiet_name", "Eve")
  await click(page, "#quiet [type=reset]")
  await expect(page, "quiet", EDITED, "reset")
})

check("quiet: reset after a refused save goes back to the start", async (page) => {
  await click(page, "#quiet_agree")
  await click(page, "#quiet [type=submit]")
  assert.equal(await page.$eval("#saved", (el) => el.textContent), "no")
  await click(page, "#quiet [type=reset]")
  await expect(page, "quiet", OLD, "reset")
})

check("layout: a control fits where it is put", async (page) => {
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
})

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/chromium",
  headless: true,
  args: ["--no-sandbox"],
})
let failed = 0
async function run({ name, run }) {
  const page = await browser.newPage()
  page.setDefaultTimeout(10000)
  await page.emulateFocusedPage(true) // the checks share a window
  const errors = []
  page.on("pageerror", (error) => errors.push(error.message))
  page.on("console", (message) => {
    if (message.type() === "error" && !message.location().url?.endsWith("/favicon.ico")) errors.push(message.text())
  })
  try {
    await page.goto(`${BASE}/forms`)
    await page.waitForSelector(".phx-connected")
    await page.waitForNetworkIdle({ idleTime: 200 })
    await run(page)
    assert.deepEqual(errors, [])
    console.log(`ok   ${name}`)
  } catch (error) {
    failed++
    console.log(`FAIL ${name}\n     ${error.message.split("\n").slice(0, 24).join("\n     ")}`)
  }
  await page.close()
}
try {
  const first = await browser.newPage() // one visit sets the session cookie that the others share
  await first.goto(`${BASE}/forms`)
  await first.close()
  await Promise.all(checks.filter(({ name }) => name.includes(process.argv[2] || "")).map(run))
} finally {
  await browser.close()
}
console.log(`${failed} failed`)
process.exit(failed ? 1 : 0)
