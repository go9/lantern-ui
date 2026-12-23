// GA1, A1, A2, A3 and A4: does what the README says, and nothing else, in a new Phoenix app.
// usage: node rubric/install.mjs [folder for screenshots]
// Needs the phx_new archive, CHROME_PATH, and Postgres with Phoenix's default login (PGPORT if not 5432).
// CACHE keeps the app's deps and build between runs.
import assert from "node:assert/strict"
import { execFileSync, spawn } from "node:child_process"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs"
import { gzipSync } from "node:zlib"
import { tmpdir } from "node:os"
import { dirname, join, resolve } from "node:path"
import puppeteer from "puppeteer-core"

const repo = resolve(import.meta.dirname, "..")
const shots = resolve(process.argv[2] || join(tmpdir(), "lantern-install"))
const cache = process.env.CACHE && resolve(process.env.CACHE)
const port = process.env.PORT || "4099"
const base = `http://localhost:${port}`
const root = mkdtempSync(join(tmpdir(), "lantern-app-"))
const app = join(root, "my_app")
mkdirSync(shots, { recursive: true })

const env = { ...process.env, MIX_ENV: "dev", PORT: port }
const run = (cwd, command, ...args) => {
  const start = Date.now()
  try {
    execFileSync(command, args, { cwd, env, stdio: ["ignore", "pipe", "pipe"], encoding: "utf8" })
  } catch (error) {
    console.log(`FAILED ${command} ${args.join(" ")}\n${error.stdout}${error.stderr}`)
    throw new Error("a step failed")
  }
  console.log(`ok ${command} ${args.join(" ")} (${((Date.now() - start) / 1000).toFixed(0)} s)`)
}
const edit = (file, change) => {
  const path = join(app, file)
  const before = readFileSync(path, "utf8")
  const after = change(before)
  assert.notEqual(after, before, `nothing to change in ${file}`)
  writeFileSync(path, after)
}

// Each README block names its file in a comment on the first line. An unknown block fails.
function followReadme() {
  const readme = readFileSync(join(repo, "README.md"), "utf8")
  const blocks = [...readme.matchAll(/^```\w+\n(.*?)^```/gms)].map(([, code]) => code)
  const places = {
    // The package as it would ship, in the folder where Hex would put it.
    "mix.exs, in deps": () => edit("mix.exs", (s) => s.replace("defp deps do\n    [", '$&\n      {:lantern_ui, path: "deps/lantern_ui"},')),
    "assets/css/app.css, below": (code) => edit("assets/css/app.css", (s) => s.replace(/^@import "tailwindcss".*\n/m, `$&${code}`)),
    "assets/js/app.js, below": (code) => edit("assets/js/app.js", (s) => s.replace(/^import topbar.*\n/m, `$&${code}`)),
    "assets/js/app.js, in place": (code) => edit("assets/js/app.js", (s) => s.replace(/^  hooks: .*\n/m, code)),
    "config/config.exs, in place": (code) => edit("config/config.exs", (s) => s.replace(/^ *~w\(js\/app\.js .*\n/m, code)),
    "root.html.heex, in place": (code) => edit("lib/my_app_web/components/layouts/root.html.heex", (s) => s.replace(/^ *<script defer .*\n/m, code)),
    "lib/my_app_web/live/team_live.ex": (code) => writeFileSync(join(app, "lib/my_app_web/live/team_live.ex"), code),
    "lib/my_app_web/router.ex, below": (code) => edit("lib/my_app_web/router.ex", (s) => s.replace(/^ *get "\/", .*\n/m, `$&${code}`)),
  }
  for (const code of blocks) {
    const place = Object.keys(places).find((name) => code.split("\n")[0].includes(name))
    assert.ok(place, `README block without a known place:\n${code}`)
    places[place](code)
    delete places[place]
  }
  assert.deepEqual(Object.keys(places), [], "the README lost a step")
}

// What a browser downloads for the first page: app.js and what it imports right away, compressed.
function firstLoad() {
  run(app, "mix", "assets.deploy")
  const files = new Set()
  const add = (file) => {
    if (files.has(file)) return
    files.add(file)
    // An `import(...)` with a bracket loads on demand.
    for (const [, path] of readFileSync(file, "utf8").matchAll(/(?:from|import)"(\.[^"]+)"/g)) add(resolve(dirname(file), path))
  }
  add(join(app, "priv/static/assets/js/app.js"))
  const bytes = [...files].reduce((sum, file) => sum + gzipSync(readFileSync(file), { level: 9 }).length, 0)
  run(app, "mix", "phx.digest.clean", "--all")
  rmSync(join(app, "priv/static/assets"), { recursive: true })
  run(app, "mix", "assets.build")
  return bytes
}

async function withServer(work) {
  const server = spawn("mix", ["phx.server"], { cwd: app, env, stdio: ["ignore", "ignore", "inherit"], detached: true })
  try {
    for (let i = 0; ; i++) {
      if (await fetch(base).then((r) => r.ok, () => false)) break
      assert.ok(i < 60, "the app does not start")
      await new Promise((resolve) => setTimeout(resolve, 500))
    }
    await work()
  } finally {
    process.kill(-server.pid)
    await new Promise((resolve) => server.on("exit", resolve))
  }
}

// The generated pages, light and dark, to compare from before and after.
async function photograph() {
  const images = {}
  for (const scheme of ["light", "dark"]) {
    for (const path of ["/", "/products", "/products/new"]) {
      const page = await browser.newPage()
      await page.emulateMediaFeatures([
        { name: "prefers-color-scheme", value: scheme },
        { name: "prefers-reduced-motion", value: "reduce" },
      ])
      await page.setViewport({ width: 1280, height: 900 })
      await page.goto(base + path, { waitUntil: "networkidle2" })
      // Phoenix draws its loading bar on a canvas and hides it when the page is connected.
      await page.waitForFunction(() =>
        !document.querySelector("[data-phx-main]:not(.phx-connected)") &&
        [...document.querySelectorAll("canvas")].every((bar) => getComputedStyle(bar).display === "none"))
      images[`${path} ${scheme}`] = await page.screenshot({ encoding: "base64" })
      await page.close()
    }
  }
  return images
}

// count: share of the pixels that differ. amount: how far they are apart on average, which is
// what `compare -metric AE` of ImageMagick 7.1.2 prints, and so what A2 was measured with.
async function difference(one, two) {
  const page = await browser.newPage()
  const result = await page.evaluate(async (...images) => {
    const [a, b] = await Promise.all(images.map(async (image) => {
      const bitmap = await createImageBitmap(await (await fetch(`data:image/png;base64,${image}`)).blob())
      const context = new OffscreenCanvas(bitmap.width, bitmap.height).getContext("2d")
      context.drawImage(bitmap, 0, 0)
      return context.getImageData(0, 0, bitmap.width, bitmap.height).data
    }))
    if (a.length !== b.length) return { count: 1, amount: 1 }
    const pixels = a.length / 4
    let [count, amount] = [0, 0]
    for (let i = 0; i < a.length; i += 4) {
      const apart = Math.abs(a[i] - b[i]) + Math.abs(a[i + 1] - b[i + 1]) + Math.abs(a[i + 2] - b[i + 2])
      if (apart) count++
      amount += apart / 3 / 255
    }
    return { count: count / pixels, amount: amount / pixels }
  }, one, two)
  await page.close()
  return result
}

async function team() {
  const page = await browser.newPage()
  await page.emulateMediaFeatures([{ name: "prefers-color-scheme", value: "light" }])
  const errors = []
  page.on("pageerror", (error) => errors.push(error.message))
  page.on("console", (message) => message.type() === "error" && errors.push(message.text()))
  await page.setViewport({ width: 1280, height: 900 })
  await page.goto(`${base}/team`, { waitUntil: "networkidle2" })
  const text = (wanted) => page.waitForFunction((wanted) => document.querySelector("main").innerText.includes(wanted), { timeout: 5000 }, wanted)
  const first = (email) => page.waitForFunction((email) => document.querySelector("tbody td").innerText.trim() === email, { timeout: 5000 }, email)

  await first("joe@example.com")
  await page.click('th a[href*="email"]')
  await first("kim@example.com")
  await page.click('[phx-click*="invite"]')
  await page.waitForSelector("#invite-form", { visible: true })
  await page.click('button[form="invite-form"]')
  await text("can't be blank")
  await page.screenshot({ path: join(shots, "team-error.png") })
  await page.type("#invite_email", "ada@example.com")
  await page.click("#invite_role")
  await page.waitForSelector('[data-part="item"][data-value="member"]', { visible: true })
  await page.click('[data-part="item"][data-value="member"]')
  await page.waitForFunction(() => new FormData(document.querySelector("#invite-form")).get("invite[role]") === "member")
  await page.click('button[form="invite-form"]')
  await text("ada@example.com")
  await page.waitForSelector("#invite-form", { hidden: true })
  await page.screenshot({ path: join(shots, "team-saved.png") })
  assert.deepEqual(errors, [], "browser console errors")
  await page.close()
}

async function gallery() {
  const read = (path) => readFileSync(path, "utf8")
  const output = execFileSync("mix", ["run", "rubric/gallery.exs"], { cwd: repo, encoding: "utf8" })
  const body = output.slice(output.indexOf("<"))
  const styles = {
    plain: ["lantern_ui_theme.css", "lantern_ui.css"].map((file) => read(join(repo, "priv/static", file))).join("\n"),
    app: read(join(app, "priv/static/assets/css/app.css")),
  }
  const images = []
  for (const [name, css] of Object.entries(styles)) {
    const page = await browser.newPage()
    await page.setViewport({ width: 800, height: 1000 })
    await page.emulateMediaFeatures([{ name: "prefers-color-scheme", value: "light" }])
    // One font for both: which one a list of fonts ends in depends on the machine, not on Lantern.
    const html = `<!doctype html><style>${css}</style>
      <style>:root{--font-sans:system-ui,sans-serif;--lantern-font:system-ui,sans-serif}html,body{margin:0;font:16px/1.5 system-ui,sans-serif;background:#fff;color:#111}</style>${body}`
    await page.setContent(html)
    const image = await page.screenshot({ encoding: "base64" })
    writeFileSync(join(shots, `gallery-${name}.html`), html)
    writeFileSync(join(shots, `gallery-${name}.png`), image, "base64")
    images.push(image)
    await page.close()
  }
  return difference(...images)
}

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/google-chrome",
  headless: true,
  args: ["--no-sandbox"],
})
try {
  run(root, "mix", "phx.new", "my_app", "--no-install")
  for (const dir of ["deps", "_build"])
    if (cache && existsSync(join(cache, dir))) renameSync(join(cache, dir), join(app, dir))
  if (env.PGPORT) edit("config/dev.exs", (s) => s.replace('hostname: "localhost",', `$& port: ${env.PGPORT},`))
  run(app, "mix", "deps.get")
  run(app, "mix", "phx.gen.live", "Shop", "Product", "products", "name:string", "price:integer")
  edit("lib/my_app_web/router.ex", (s) => s.replace(/^ *get "\/", .*\n/m, `$&
    live "/products", ProductLive.Index, :index
    live "/products/new", ProductLive.Form, :new
    live "/products/:id", ProductLive.Show, :show
    live "/products/:id/edit", ProductLive.Form, :edit
`))
  run(app, "mix", "setup")
  let before
  const bytes = firstLoad()
  await withServer(async () => (before = await photograph()))

  rmSync(join(app, "deps/lantern_ui"), { recursive: true, force: true })
  run(repo, "mix", "hex.build", "--unpack", "-o", join(app, "deps/lantern_ui"))
  followReadme()
  run(app, "mix", "deps.get")
  run(app, "mix", "compile", "--warnings-as-errors")
  console.log("A1 generated pages and Lantern compile without a warning -> yes")
  const grown = firstLoad() - bytes
  const promised = 1000 * readFileSync(join(repo, "README.md"), "utf8").match(/(\d+) KB \(compressed\)/)[1]
  assert.ok(Math.abs(grown - promised) < 1000, `the README says ${promised} B, measured: ${grown} B`)
  console.log(`A4 JavaScript of the first page in a new app: ${bytes} B, with Lantern ${grown} B more, limit 24000 B -> ${grown <= 24000 ? "yes" : "no"}`)

  await withServer(async () => {
    await team()
    console.log(`GA1 the README page sorts, its dialog shows an error, saves and closes, 0 console errors -> yes (${shots}/team-*.png)`)
    const after = await photograph()
    const changed = []
    for (const [name, image] of Object.entries(before)) {
      const { count } = await difference(image, after[name])
      if (count) changed.push(`${name}: ${(count * 100).toFixed(2)} % of the pixels`)
    }
    console.log(`A3 generated pages that look different with Lantern: ${changed.length} -> ${changed.length ? "no" : "yes"} ${changed.join(", ")}`)
    process.exitCode = changed.length ? 1 : 0
  })

  const { count, amount } = await gallery()
  console.log(`A2 components without Tailwind against inside the app: ${(amount * 100).toFixed(2)} % (compare -metric AE), limit 0.5 % -> ${amount <= 0.005 ? "yes" : "no"}. Pixels that differ at all: ${(count * 100).toFixed(2)} %`)
  if (amount > 0.005 || grown > 24000) process.exitCode = 1
} finally {
  await browser.close()
  if (cache && existsSync(join(app, "_build"))) {
    rmSync(join(app, "deps/lantern_ui"), { recursive: true, force: true })
    mkdirSync(cache, { recursive: true })
    for (const dir of ["deps", "_build"]) renameSync(join(app, dir), join(cache, dir))
  }
  rmSync(root, { recursive: true, force: true })
}
