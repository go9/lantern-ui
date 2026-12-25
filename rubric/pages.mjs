// Every page of the demo, for axe_all.mjs and phone_all.mjs.
import { launch } from "../test/qa/browser.mjs"
import { watchNetwork } from "../test/qa/idle.mjs"

const base = process.argv[2]
const only = process.argv[3]
const browser = await launch()

// `viewport` as Puppeteer has it. The media features stay the same for every visit.
export async function visit(path, scheme, viewport, work) {
  const { hasTouch, isMobile } = viewport
  const page = await browser.newPage({ hasTouch, isMobile })
  const idle = watchNetwork(page)
  try {
    await page.setBypassCSP(true)
    await page.emulateMediaFeatures([
      { name: "prefers-color-scheme", value: scheme },
      { name: "prefers-reduced-motion", value: "reduce" },
    ])
    await page.setViewport(viewport)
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

// Runs `work(page, path, scheme)` on all `pages` in every scheme, and answers with the paths.
export async function everyPage(pages, schemes, viewport, work) {
  const links = (page) =>
    page.$$eval("a[href]", (all) => all.map((a) => new URL(a.href)).filter((url) => url.origin === location.origin).map((url) => url.pathname))
  // The first page alone: two at once would each get a session cookie of their own, and LiveView
  // loads the page again whose cookie lost.
  const home = await visit("/", "light", viewport, links)
  const paths = [...new Set([...home, ...(await visit("/components", "light", viewport, links))])]
    .filter((path) => pages.test(path) && !/\.\w+$/.test(path) && (!only || path.endsWith(only))) // no pictures or other files
    .sort()
  if (!paths.length) throw new Error(`no docs pages found at ${base}`)
  const jobs = paths.flatMap((path) => schemes.map((scheme) => ({ path, scheme })))
  await Promise.all(
    Array.from({ length: Number(process.env.QA_WORKERS || 4) }, async () => {
      for (let job; (job = jobs.shift()); )
        await visit(job.path, job.scheme, viewport, (page) => work(page, job.path, job.scheme))
    }),
  )
  await browser.close()
  return paths
}
