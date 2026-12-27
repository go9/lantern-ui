// The preset `ember` where only a part of the page has it: every mark is seen, light and dark.
// PORT=4013 MIX_ENV=test mix run --no-halt test/qa/server.exs & BASE=http://127.0.0.1:4013 node test/qa/ember.mjs
import assert from "node:assert/strict"
import { launch } from "./browser.mjs"

const base = process.env.BASE || "http://127.0.0.1:4013"
const browser = await launch()
const page = await browser.newPage()

const parts = `<input type="checkbox" class="lui-checkbox" checked>
  <ol class="lui-steps"><li data-state="waiting"><span class="lui-steps-mark"></span></li></ol>`
const themed = (inside, mode = "") => `<div data-lantern-theme="ember" class="${mode}">${inside}</div>`
const places = {
  "on its own": themed(parts),
  "in a dark page": `<div class="dark">${themed(parts)}</div>`,
  "dark itself": themed(parts, "dark"),
  "around a dark part": themed(`<div class="dark">${parts}</div>`),
  "light in a dark page": `<div class="dark">${themed(parts, "light")}</div>`,
}

try {
  // `system` is a computer that is dark, on a page that does not say which it wants.
  for (const system of ["light", "dark"]) {
    await page.emulateMediaFeatures([{ name: "prefers-color-scheme", value: system }])
    await page.goto(`${base}/table_parts`)
    await page.waitForSelector(".phx-connected")
    for (const [place, html] of Object.entries(places)) {
      const seen = await page.evaluate((html) => {
        document.querySelector("#ember")?.remove()
        document.body.insertAdjacentHTML("beforeend", `<div id="ember">${html}</div>`)
        const ctx = document.createElement("canvas").getContext("2d", { willReadFrequently: true })
        const light = (color) => {
          ctx.fillStyle = color
          ctx.fillRect(0, 0, 1, 1)
          const [r, g, b] = [...ctx.getImageData(0, 0, 1, 1).data].map((v) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4))
          return 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        const contrast = (a, b) => {
          const [low, high] = [light(a), light(b)].sort((x, y) => x - y)
          return (high + 0.05) / (low + 0.05)
        }
        const box = document.querySelector("#ember .lui-checkbox")
        const tick = getComputedStyle(box, "::before")
        const mark = document.querySelector("#ember .lui-steps-mark")
        const under = document.createElement("i")
        under.style.color = "var(--lantern-surface)"
        mark.append(under)
        box.getAnimations().forEach((move) => move.finish())
        return {
          drawn: tick.maskImage.startsWith("url") && parseFloat(tick.height) > 8 && getComputedStyle(box).backgroundImage === "none",
          tick: contrast(tick.backgroundColor, getComputedStyle(box).backgroundColor),
          waiting: contrast(getComputedStyle(mark).borderTopColor, getComputedStyle(under).color),
        }
      }, html)
      assert.ok(seen.drawn, `${place}, ${system}: the tick is drawn`)
      assert.ok(seen.tick >= 4.5, `${place}, ${system}: the tick is ${seen.tick.toFixed(2)}:1`)
      assert.ok(seen.waiting >= 3, `${place}, ${system}: a waiting step is ${seen.waiting.toFixed(2)}:1`)
    }
  }
  console.log("ember: the tick and a waiting step are seen in every place")
} finally {
  await browser.close()
}
