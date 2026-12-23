// The browser of a check: Chrome with Puppeteer, or with BROWSER=webkit or BROWSER=firefox the engine
// that Playwright ships. Its pages answer to the Puppeteer calls these scripts use.
//   npx playwright-core install webkit firefox
// WebKit on Linux draws no frames without a window: there set HEADED=1. Each browser then has a screen
// (Xvfb) of its own: on a shared one the window of another browser takes the mouse away.
import { spawn } from "node:child_process"

export const engine = process.env.BROWSER || "chrome"

export async function launch() {
  if (engine === "chrome") {
    const { default: puppeteer } = await import("puppeteer-core")
    const executablePath = process.env.CHROME_PATH || "/usr/bin/google-chrome"
    return puppeteer.launch({ executablePath, headless: true, args: ["--no-sandbox"] })
  }
  const DISPLAY = process.env.HEADED && (await ownScreen())
  const browser = await (await import("playwright-core"))[engine].launch(DISPLAY ? { headless: false, env: { ...process.env, DISPLAY } } : {})
  const context = async (options) => {
    // `bypassCSP` as Puppeteer's own `evaluate` does; axe needs it for its style tag too.
    const context = await browser.newContext({ bypassCSP: true, ...options })
    const { newPage } = context
    context.newPage = async () => adapt(await newPage.call(context))
    return context
  }
  return {
    createBrowserContext: context,
    close: () => browser.close(),
    async newPage(options) {
      const own = await context(options)
      const page = await own.newPage()
      page.close = () => own.close()
      return page
    },
  }
}

async function ownScreen() {
  const screen = spawn("Xvfb", ["-displayfd", "3", "-screen", "0", "1600x1200x24"], { stdio: ["ignore", "ignore", "ignore", "pipe"] })
  process.on("exit", () => screen.kill())
  // To the end: Xvfb writes in two parts, and dies when nobody reads the second.
  let number = ""
  for await (const part of screen.stdio[3]) number += part
  screen.unref()
  return `:${number.trim()}`
}

// Playwright takes one argument where Puppeteer takes many.
const spread = (fn, args) =>
  typeof fn === "string" || args.length < 2 ? [fn, ...args] : [`(${fn})(...${JSON.stringify(args)})`]

function adapt(page) {
  const { goto, evaluate, waitForSelector, waitForFunction } = page
  const wheel = page.mouse.wheel.bind(page.mouse)
  return Object.assign(page, {
    goto: (url, { waitUntil, ...options } = {}) =>
      goto.call(page, url, { ...options, waitUntil: waitUntil?.replace(/networkidle\d/, "networkidle") }),
    evaluate: (fn, ...args) => evaluate.apply(page, spread(fn, args)),
    waitForSelector: (selector, { visible, ...options } = {}) =>
      waitForSelector.call(page, selector, { ...options, state: visible ? "visible" : "attached" }),
    waitForFunction: (fn, options, arg) => waitForFunction.call(page, fn, arg, options),
    setViewport: ({ width, height }) => page.setViewportSize({ width, height }),
    setBypassCSP: async () => {},
    waitForNetworkIdle: () => page.waitForLoadState("networkidle"),
    emulateMediaType: (media) => page.emulateMedia({ media }),
    emulateMediaFeatures: (features) =>
      page.emulateMedia(
        Object.fromEntries(features.map(({ name, value }) => [name.replace("prefers-", "").replace(/-(.)/g, (_, c) => c.toUpperCase()), value])),
      ),
    mouse: Object.assign(page.mouse, { wheel: ({ deltaX = 0, deltaY = 0 }) => wheel(deltaX, deltaY) }),
  })
}
