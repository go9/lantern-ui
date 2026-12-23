// A5: critical and serious axe findings on every docs page of the demo, in light and dark.
// usage: node rubric/axe_all.mjs <demo URL>
import { readFileSync } from "node:fs"
import { createRequire } from "node:module"
import puppeteer from "puppeteer-core"
import { watchNetwork } from "../test/qa/idle.mjs"

const base = process.argv[2]
const axe = readFileSync(createRequire(import.meta.url).resolve("axe-core/axe.min.js"), "utf8")
const known = readFileSync(new URL("../test/known_failures/axe.txt", import.meta.url), "utf8").split("\n").filter((line) => line && !line.startsWith("#"))
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/google-chrome",
  headless: true,
  args: ["--no-sandbox"],
})

async function visit(path, scheme, work) {
  const page = await browser.newPage()
  const idle = watchNetwork(page)
  try {
    await page.setBypassCSP(true)
    await page.emulateMediaFeatures([
      { name: "prefers-color-scheme", value: scheme },
      { name: "prefers-reduced-motion", value: "reduce" },
    ])
    await page.setViewport({ width: 1280, height: 900 })
    const response = await page.goto(base + path, { waitUntil: "load", timeout: 60000 })
    if (!response.ok()) throw new Error(`${path} answers ${response.status()}`)
    // A tab in the background draws no frames. There even the shortest transition stays at its
    // start, such as a button that was disabled, and a wait has to poll on a timer.
    await page.addStyleTag({ content: "*, ::before, ::after { transition: none !important }" })
    await page.waitForFunction(() => !document.querySelector("[data-phx-main]:not(.phx-connected)"), { polling: 100 })
    await idle(300) // hooks that load on demand
    return await work(page)
  } finally {
    await page.close()
  }
}

const links = (page) =>
  page.$$eval("a[href]", (all) => all.map((a) => new URL(a.href)).filter((url) => url.origin === location.origin).map((url) => url.pathname))
// The first page alone: two at once would each get a session cookie of their own, and LiveView
// loads the page again whose cookie lost.
const home = await visit("/", "light", links)
const paths = [...new Set([...home, ...(await visit("/components", "light", links))])]
  .filter((path) => /^\/(components|docs)\/./.test(path))
  .sort()
if (!paths.length) throw new Error(`no docs pages found at ${base}`)

const findings = []
const jobs = paths.flatMap((path) => ["light", "dark"].map((scheme) => ({ path, scheme })))
const total = jobs.length
await Promise.all(
  Array.from({ length: 4 }, async () => {
    for (let job; (job = jobs.shift()); ) {
      const { path, scheme } = job
      const violations = await visit(path, scheme, async (page) => {
        await page.evaluate(axe)
        return page.evaluate(async () => {
          const { violations } = await window.axe.run(document, { resultTypes: ["violations"] })
          return violations
            .filter(({ impact }) => impact === "critical" || impact === "serious")
            .map(({ id, nodes }) => ({ id, targets: nodes.map((node) => node.target.join(" ")) }))
        })
      })
      for (const { id, targets } of violations) findings.push({ key: `${path} ${scheme} ${id}`, targets })
    }
  }),
)
await browser.close()

findings.sort((a, b) => a.key.localeCompare(b.key))
for (const { key, targets } of findings)
  console.log(`${known.includes(key) ? "known" : "NEW"} ${key}: ${targets.length} (${targets.slice(0, 2).join(" | ")})`)
const added = findings.filter(({ key }) => !known.includes(key))
const fixed = known.filter((key) => !findings.some((finding) => finding.key === key))
if (fixed.length) console.log(`fixed, delete from test/known_failures/axe.txt:\n${fixed.join("\n")}`)
console.log(`A5 ${paths.length} pages, ${total} runs, ${findings.length} findings (${added.length} new, ${fixed.length} fixed) -> ${findings.length ? "no" : "yes"}`)
process.exitCode = added.length || fixed.length ? 1 : 0
