// What people write in the prompt bar is never lost and never sent twice, against a real LiveView:
// node test/qa/prompt_bar.mjs [name filter]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import assert from "node:assert/strict"
import { mkdtempSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import puppeteer from "puppeteer-core"

import { watchNetwork } from "./idle.mjs"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
assert.equal((await fetch(`${BASE}/prompt_bar`)).status, 200)

const dir = mkdtempSync(join(tmpdir(), "lantern-prompt-"))
const files = ["a.txt", "b.txt", "c.txt"].map((name) => join(dir, name))
for (const file of files) writeFileSync(file, "x".repeat(50_000))
const large = join(dir, "large.txt")
writeFileSync(large, "x".repeat(70_000))

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))

// What a person does and sees.
const bar = (page) => ({
  page,
  type: (text, options) => page.type("#p textarea", text, options),
  key: (key) => page.keyboard.press(key),
  enter: () => page.keyboard.press("Enter"),
  text: () => page.$eval("#p textarea", (el) => el.value),
  ready: () => page.$eval("#p-send", (el) => !el.disabled),
  got: () => page.$eval("#got", (el) => JSON.parse(el.textContent)),
  button: (text) => page.evaluate((text) => [...document.querySelectorAll("button")].find((b) => b.textContent.trim() === text).click(), text),
  attach: async (...paths) => (await page.$('#p input[type="file"]')).uploadFile(...paths),
  uploaded: (count) =>
    page.waitForFunction((n) => document.querySelectorAll('#p [data-part="file"]').length === n && !document.querySelector("#p [role=progressbar]"), {}, count),
  until: (count) => page.waitForFunction((n) => JSON.parse(document.querySelector("#got").textContent).length >= n, { polling: 20 }, count),
  quiet: async () => {
    await sleep(80)
    await page.waitForFunction(() => !document.querySelector("[data-phx-ref-src]"), { polling: 20 })
    await sleep(80)
  },
  drop: async (ms = 100) => {
    await page.evaluate(() => new Promise((done) => liveSocket.disconnect(done)))
    await sleep(ms)
  },
  back: async () => {
    await page.evaluate(() => liveSocket.connect())
    await page.waitForFunction(() => liveSocket.main.isConnected() && document.querySelector(".phx-connected"))
    await sleep(100)
  },
})
const texts = async (b) => (await b.got()).map(({ text }) => text)
const ids = async (b) => new Set((await b.got()).map(({ id }) => id)).size

const checks = {
  "a file goes along once, and the bar is empty after it": ["", async (b) => {
    await b.attach(files[0])
    await b.uploaded(1)
    await b.type("look")
    await b.enter()
    await b.until(1)
    await b.enter()
    await b.quiet()
    await b.enter()
    await b.quiet()
    assert.deepEqual((await b.got()).map(({ text, files }) => [text, files]), [["look", ["a.txt"]]])
    assert.equal(await b.text(), "")
    assert.equal(await b.ready(), false)
  }],
  "a file without text goes along once": ["?delay=200", async (b) => {
    await b.attach(files[0])
    await b.uploaded(1)
    await b.page.focus("#p textarea")
    for (let i = 0; i < 12; i++) await b.enter(), await sleep(40)
    await b.quiet()
    assert.deepEqual((await b.got()).map(({ files }) => files), [["a.txt"]])
  }],
  "Send waits for a file on its way": ["?upload=100", async (b) => {
    await b.attach(files[0])
    await b.page.waitForSelector("#p [role=progressbar]")
    await b.type("look")
    await b.enter()
    await b.uploaded(1)
    assert.deepEqual([await b.text(), await b.got()], ["look", []])
    await b.quiet()
    await b.enter()
    await b.until(1)
    await b.quiet()
    assert.deepEqual((await b.got()).map(({ text, files }) => [text, files]), [["look", ["a.txt"]]])
    assert.equal(await b.text(), "")
  }],
  "Enter in the moment a file is picked waits for it too": ["?upload=50", async (b) => {
    await b.type("look")
    await b.attach(files[0])
    await b.enter()
    await b.uploaded(1)
    await b.quiet()
    assert.deepEqual([await b.text(), await b.got()], ["look", []])
    await b.enter()
    await b.until(1)
    assert.deepEqual((await b.got()).map(({ text, files }) => [text, files]), [["look", ["a.txt"]]])
  }],
  "Send uploads a file first, without auto_upload": ["?manual&upload=100", async (b) => {
    await b.attach(files[0])
    await b.type("look")
    await b.quiet()
    await b.enter()
    await b.type(" next")
    await b.until(1)
    await b.quiet()
    assert.deepEqual((await b.got()).map(({ text, files }) => [text, files]), [["look", ["a.txt"]]])
    assert.equal(await b.text(), " next")
    assert.equal(await b.ready(), true)
  }],
  "Enter in the moment a file is picked that is too large keeps the text": ["", async (b) => {
    await b.type("look")
    await b.attach(large)
    await b.enter()
    await sleep(400)
    await b.quiet()
    assert.deepEqual([await b.text(), await b.got()], ["look", []])
  }],
  "a file that is added during a send belongs to the next": ["?delay=700", async (b) => {
    await b.type("one")
    await b.enter()
    await sleep(100)
    await b.attach(files[0])
    await b.until(1)
    await b.uploaded(1)
    await b.type("two")
    assert.equal(await b.text(), "two")
    await b.enter()
    await b.until(2)
    assert.deepEqual((await b.got()).map(({ text, files }) => [text, files]), [["one", []], ["two", ["a.txt"]]])
  }],
  "typing during a slow send is the next draft": ["?delay=700", async (b) => {
    await b.type("one")
    await b.enter()
    await b.type(" two")
    assert.equal(await b.ready(), false)
    await b.enter()
    await b.until(1)
    await b.page.waitForFunction(() => !document.querySelector("#p-send").disabled, { timeout: 300 })
    assert.equal(await b.text(), " two")
    await b.quiet()
    assert.equal(await b.page.$eval("#typed", (el) => el.textContent), " two", "the server knows the draft")
    await b.enter()
    await b.until(2)
    await b.quiet()
    assert.deepEqual(await texts(b), ["one", " two"])
    assert.equal(await b.text(), "")
  }],
  "the same without on_change": ["?delay=700&plain", async (b) => {
    await b.type("one")
    await b.enter()
    await b.type(" two")
    await b.until(1)
    await b.page.waitForFunction(() => !document.querySelector("#p-send").disabled, { timeout: 300 })
    assert.equal(await b.text(), " two")
  }],
  "someone who does not stop typing can send again": ["?delay=700", async (b) => {
    await b.type("one")
    await b.enter()
    let soon
    b.until(1).then(() => sleep(100)).then(() => b.ready()).then((ready) => (soon = ready), () => {})
    await b.type("x".repeat(40), { delay: 50 })
    assert.equal(soon, true)
    assert.equal(await b.text(), "x".repeat(40))
  }],
  "a caret in the next draft stays where it is": ["?delay=700", async (b) => {
    await b.type("one")
    await b.enter()
    await b.type("abcd")
    await b.key("ArrowLeft")
    await b.key("ArrowLeft")
    await b.until(1)
    await b.quiet()
    await b.type("-")
    assert.equal(await b.text(), "ab-cd")
  }],
  "a connection lost in the middle of a send": ["?delay=700", async (b) => {
    await b.type("one")
    await b.enter()
    await sleep(200)
    await b.drop(900)
    assert.equal(await b.text(), "one")
    await b.back()
    assert.equal(await b.text(), "one", "nobody knows whether it arrived")
    await b.enter()
    await b.quiet()
    assert.equal(await ids(b), 1, "an app sees that it is the same message")
    assert.equal(await b.text(), "")
  }],
  "the same after it arrived, with a file": ["?late=700", async (b) => {
    await b.attach(files[0])
    await b.uploaded(1)
    await b.type("look")
    await b.enter()
    await sleep(200)
    await b.drop(900)
    await b.back()
    assert.equal((await b.got()).length, 1)
    assert.equal(await b.text(), "look")
    await b.enter()
    await b.until(2)
    await b.quiet()
    assert.equal(await ids(b), 1, "an app sees that it is the same message, though the file is gone")
    assert.equal(await b.text(), "")
  }],
  "what was typed before the connection was lost stays": ["?delay=700", async (b) => {
    await b.type("one")
    await b.enter()
    await b.type(" two")
    await b.drop(900)
    await b.back()
    assert.equal(await b.text(), "one two")
    assert.equal(await b.ready(), true)
  }],
  "a send without a connection waits for the person": ["", async (b) => {
    await b.drop()
    await b.type("one")
    await b.enter()
    await b.enter()
    assert.equal(await b.text(), "one")
    await b.back()
    assert.equal(await b.text(), "one")
    await b.enter()
    await b.until(1)
    await b.quiet()
    assert.deepEqual(await texts(b), ["one"])
    assert.equal(await b.text(), "")
  }],
  "a LiveView that crashes on it gives the text back": ["", async (b) => {
    await b.type("crash")
    await b.enter()
    await sleep(1500)
    assert.equal(await b.text(), "crash")
    assert.equal(await b.ready(), true)
  }],
  "an error keeps the text and the file, and the id": ["?delay=100", async (b) => {
    const id = () => b.page.$eval('#p [name="message_id"]', (el) => el.value)
    await b.attach(files[0])
    await b.uploaded(1)
    await b.type("refuse")
    await b.enter()
    const first = await id()
    await b.page.waitForSelector("#p[data-error]")
    await b.quiet()
    assert.equal(await b.text(), "refuse")
    await b.uploaded(1)
    await b.enter()
    assert.equal(await id(), first)
    await b.quiet()
    await b.page.$eval("#p textarea", (el) => el.select())
    await b.type("fine")
    await b.enter()
    await b.until(1)
    await b.quiet()
    assert.notEqual((await b.got())[0].id, first)
    assert.deepEqual((await b.got())[0].files, ["a.txt"])
    assert.equal(await b.text(), "")
  }],
  "only a new value replaces a draft": ["", async (b) => {
    const blur = () => b.page.evaluate(() => document.activeElement.blur())
    const give = async (value) => (await blur(), await b.button(value), await b.quiet())
    await give("First idea")
    assert.equal(await b.text(), "First idea")
    await b.page.focus("#p textarea")
    await b.key("End")
    await b.type("!")
    await give("First idea")
    assert.equal(await b.text(), "First idea!")
    await give("none")
    assert.equal(await b.text(), "First idea!")
    await give("First idea")
    assert.equal(await b.text(), "First idea", "offered again after nil")
    await give("Second idea")
    assert.equal(await b.text(), "Second idea")
    await b.type("?")
    await blur()
    await b.drop()
    await b.back()
    assert.equal(await b.text(), "Second idea?", "the server starts again without a value")
    await give("Second idea")
    assert.equal(await b.text(), "Second idea")
  }],
  "too many files hold Send": ["", async (b) => {
    await b.attach(...files)
    await b.page.waitForSelector("#p .lui-agent-prompt-note[role=alert]")
    await b.type("look")
    await b.quiet()
    assert.equal(await b.ready(), false)
    await b.page.click('#p [data-part="file"] button')
    await b.uploaded(2)
    await b.quiet()
    assert.equal(await b.ready(), true)
    await b.page.click("#p-send")
    await b.until(1)
    assert.deepEqual((await b.got())[0].files.sort(), ["b.txt", "c.txt"])
  }],
  "a source that goes while it is highlighted": ["", async (b) => {
    await b.type("@so")
    await b.button("Sales Mail")
    await b.quiet()
    await b.page.focus("#p textarea")
    await b.enter()
    await b.quiet()
    assert.deepEqual(await texts(b), [], "the raw @so is not sent")
    assert.equal(await b.text(), "@so")
  }],
  "the model in use is in view among 500": ["", async (b) => {
    await b.page.click("#models button")
    await sleep(300)
    const [row, list] = await b.page.evaluate(() =>
      [document.querySelector('#models [aria-selected="true"]'), document.querySelector("#models-list")].map((el) => {
        const { top, bottom } = el.getBoundingClientRect()
        return { top, bottom }
      }))
    assert.ok(row.top >= list.top - 1 && row.bottom <= list.bottom + 1, JSON.stringify({ row, list }))
  }],
  "long text gets a line of its own, and gives it back": ["", async (b) => {
    const wide = () => b.page.$eval("#p .lui-agent-prompt-row", (el) => el.hasAttribute("data-wide"))
    await b.page.setViewport({ width: 600, height: 800 })
    assert.equal(await wide(), false)
    await b.type("long ".repeat(20))
    assert.equal(await wide(), true)
    await b.page.$eval("#p textarea", (el) => el.select())
    await b.key("Backspace")
    assert.equal(await wide(), false)
  }],
  "a small one shows its tools while it is used, and nothing moves away under a press": ["?size=sm", async (b) => {
    const tools = () => b.page.$eval("#p .lui-agent-prompt-tools", (el) => el.offsetHeight > 1)
    assert.equal(await tools(), false)
    await b.page.click("#p textarea")
    assert.equal(await tools(), true)
    await b.page.click("#models button")
    await b.page.waitForFunction(() => document.activeElement.closest("#models"))
    await sleep(300)
    await b.key("ArrowDown")
    await b.enter()
    await b.page.waitForFunction(() => document.querySelector("#models button").textContent.includes("451"))
    assert.equal(await tools(), true)

    const { x, y } = await (await b.page.$("#elsewhere")).clickablePoint()
    await b.page.mouse.move(x, y)
    await b.page.mouse.down()
    await sleep(400)
    assert.equal(await tools(), true)
    await b.page.mouse.up()
    await sleep(400)
    assert.equal(await tools(), false)

    // Safari gives a pressed button no focus.
    await b.page.click("#p textarea")
    await b.page.click("#plain")
    await sleep(400)
    assert.equal(await tools(), true)
    await b.page.click("#elsewhere")
    await sleep(400)
    assert.equal(await tools(), false)

    // From below, the Tab key gets to the tools before it gets to the field.
    await b.page.focus("#search input")
    await b.page.keyboard.down("Shift")
    await b.page.keyboard.press("Tab")
    await b.page.keyboard.up("Shift")
    assert.equal(await b.page.evaluate(() => document.activeElement.id), "plain")
    assert.equal(await tools(), true)

    await b.type("a draft")
    await b.page.focus("#elsewhere")
    await sleep(400)
    assert.equal(await tools(), true)
  }],
  "nothing is wider than a phone, and 500 results scroll": ["", async (b) => {
    await b.page.setViewport({ width: 390, height: 800 })
    await sleep(100)
    const { width, height } = await b.page.evaluate(() => ({
      width: document.documentElement.scrollWidth,
      height: document.querySelector("#search").offsetHeight,
    }))
    assert.equal(width, 390)
    assert.ok(height < 600, `${height}px`)
    await b.page.focus("#search input")
    for (let i = 0; i < 20; i++) await b.key("ArrowDown")
    const seen = await b.page.evaluate(() => {
      const row = document.getElementById(document.querySelector("#search input").getAttribute("aria-activedescendant")).getBoundingClientRect()
      const card = document.querySelector("#search").getBoundingClientRect()
      return row.top >= card.top && row.bottom <= card.bottom
    })
    assert.ok(seen, "the arrows scroll")
  }],
}

const browser = await puppeteer.launch({ executablePath: process.env.CHROME_PATH || "/usr/bin/chromium", headless: true, args: ["--no-sandbox"] })
const queue = Object.keys(checks).filter((name) => name.includes(process.argv[2] ?? ""))
const total = queue.length
let failed = 0
async function worker() {
  while (queue.length) {
    const name = queue.shift()
    const [query, check] = checks[name]
    const page = await browser.newPage()
    const idle = watchNetwork(page)
    page.setDefaultTimeout(4000)
    const errors = []
    page.on("pageerror", ({ message }) => errors.push(message))
    // Several pages at once, and each has the focus.
    await (await page.createCDPSession()).send("Emulation.setFocusEmulationEnabled", { enabled: true })
    try {
      await page.goto(`${BASE}/prompt_bar${query || "?"}&page=${Math.random()}`)
      await page.waitForSelector(".phx-connected")
      await idle() // the scripts that load on demand
      await check(bar(page))
      assert.deepEqual(errors, [])
      console.log(`ok   ${name}`)
    } catch ({ message }) {
      failed++
      console.log(`FAIL ${name}: ${message.split("\n").slice(0, 12).join(" ")}`)
    }
    await page.close()
  }
}
await Promise.all([1, 2, 3, 4, 5].map(worker))
await browser.close()
console.log(`${total - failed} of ${total} passed`)
process.exit(failed ? 1 : 0)
