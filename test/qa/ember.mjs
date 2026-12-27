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

  // One settings section is one panel. What stands right in it has no box; what is deeper in, or beside another card, keeps its own.
  const card = (id, body) =>
    `<div class="lui-card" id="${id}"><div class="lui-card-head"><h3 class="lui-card-title">Title</h3></div><div class="lui-card-body">${body}</div></div>`
  const table = (id) =>
    `<div class="lui-table-wrap" id="${id}"><table class="lui-table"><tbody class="lui-tbody"><tr class="lui-tr"><td class="lui-td">Cell</td></tr></tbody></table></div>`
  const section = (id, body) =>
    `<section class="lui-settings-section" id="${id}"><div class="lui-settings-section-head"><h3>Name</h3></div><div class="lui-settings-section-body">${body}</div></section>`
  const sections =
    section("s-grid", `<div class="lui-card-grid">${card("grid-a", "One")}${card("grid-b", table("grid-table"))}</div>`) +
    section("s-pair", card("pair-a", "One") + card("pair-b", "Two")) +
    section("s-lone", card("lone", table("lone-table"))) +
    section("s-table", table("table") + card("lone-too", "One"))
  for (const layout of ["split", "stacked"]) {
    const boxes = await page.evaluate((html) => {
      document.querySelector("#ember")?.remove()
      document.body.insertAdjacentHTML("beforeend", `<div id="ember">${html}</div>`)
      const left = (el, edge) => Math.round(el.getBoundingClientRect().left + (edge ? parseFloat(getComputedStyle(el).paddingLeft) : 0))
      const all = [...document.querySelectorAll("#ember :is(.lui-settings-section, .lui-card, .lui-table-wrap)")]
      return Object.fromEntries(
        all.map((el) => {
          const style = getComputedStyle(el)
          const [head, body] = [".lui-card-head", ".lui-card-body"].map((name) => el.querySelector(`:scope > ${name}`))
          return [
            el.id,
            {
              boxed: ["Top", "Right", "Bottom", "Left"].every((side) => parseFloat(style[`border${side}Width`]) > 0) && style.backgroundColor !== "rgba(0, 0, 0, 0)",
              inset: body && [head, body].map((part) => left(part, true) - left(el)),
              cell: el.matches(".lui-table-wrap") && parseFloat(getComputedStyle(el.querySelector("td")).paddingLeft),
            },
          ]
        }),
      )
    }, themed(`<div class="lui-settings-page" data-layout="${layout}"><div class="lui-settings-page-body"><div class="lui-settings-panel">${sections}<form>${section("s-form", "One")}</form></div></div></div>`))
    for (const id of ["s-grid", "s-pair", "s-lone", "s-table", "s-form", "grid-a", "grid-b", "pair-a", "pair-b"]) assert.ok(boxes[id].boxed, `${layout}: ${id} has its box`)
    for (const id of ["lone", "lone-too", "lone-table", "table"]) assert.ok(!boxes[id].boxed, `${layout}: ${id} has no box in the panel`)
    for (const id of ["grid-a", "grid-b", "pair-a", "pair-b"]) assert.deepEqual(boxes[id].inset, [17, 17], `${layout}: the title and the text of ${id} start in one line`)
    for (const id of ["lone", "lone-too"]) assert.deepEqual(boxes[id].inset, [0, 0], `${layout}: the title and the text of ${id} start at the edge`)
    assert.ok(boxes["grid-table"].cell > 0 && boxes["lone-table"].cell === 0 && boxes.table.cell === 0, `${layout}: only a table right in the section starts at the edge`)
    if (process.env.QA_SHOTS) await page.screenshot({ path: `${process.env.QA_SHOTS}/ember-sections-${layout}.png`, fullPage: true })
  }
  console.log("ember: a settings section is one panel, and cards in a grid keep theirs")
} finally {
  await browser.close()
}
