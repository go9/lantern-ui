// What lantern_ui_tailwind.css has to define: the token utilities and CSS
// variables each app uses that neither Tailwind nor its own CSS defines.
//
//   npm i --no-save tailwindcss@4 @tailwindcss/node@4 @tailwindcss/oxide@4
//   node test/qa/tailwind_usage.mjs [--with-layer] <app or lantern checkout>...
//
// The app's import of the layer is dropped first; --with-layer keeps it, so the
// list is then what is still missing. Prints name, total uses, uses per app.
// shortcut: plain words shaped like a utility (`text-align`) are listed too;
// a reader skips them.
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs"
import { createRequire } from "node:module"
import path from "node:path"
import { __unstable__loadDesignSystem as load } from "@tailwindcss/node"
import { Scanner } from "@tailwindcss/oxide"

const withLayer = process.argv.includes("--with-layer")
const FAMILY = /^(bg|text|border|ring|inset-ring|outline|divide|fill|stroke|from|via|to|shadow|rounded|accent|caret|decoration|placeholder|font)-/
const LAYER = /@import "[^"]*lantern_ui_(compat|tailwind)\.css";/g
const read = (file) => readFileSync(file, "utf8")

const walk = (dir) =>
  statSync(dir).isFile() ? [dir] : readdirSync(dir).flatMap((name) => {
    const file = path.join(dir, name)
    if (/^(node_modules|vendor|deps|static)$|heroicons/.test(name)) return []
    return statSync(file).isDirectory() || /\.(ex|heex|css|js|md)$/.test(name) ? walk(file) : []
  })

// `hover:bg-card/50!` -> `bg-card`
const base = (candidate) => {
  let depth = 0
  let start = 0
  ;[...candidate].forEach((c, i) => {
    if ("[(".includes(c)) depth++
    else if ("])".includes(c)) depth--
    else if (c === ":" && !depth) start = i + 1
  })
  return candidate.slice(start).replace(/^[!-]+|!$/g, "").replace(/\/[^/\]]*$/, "")
}

// App CSS with its local imports inlined. @apply goes: an unknown name in it aborts the load.
const inline = (file) =>
  read(file)
    .replace(withLayer ? /$^/ : LAYER, "")
    .replace(/@import "(\.\/[^"]+)";/g, (_, file2) => inline(path.join(path.dirname(file), file2)))
    .replace(/@apply [^;]+;/g, "")

const definitions = (text) =>
  [...text.matchAll(/(?:^|[\s{;"'`])(--[\w-]+)["'`]?\s*[:=]|setProperty\(\s*["'`](--[\w-]+)/g)].map((m) => m[1] ?? m[2])

const utilities = {}
const variables = {}
const add = (table, key, app, n) => ((table[key] ??= {})[app] = (table[key][app] ?? 0) + n)

for (const app of process.argv.slice(2).filter((arg) => !arg.startsWith("--"))) {
  const name = path.basename(path.resolve(app))
  const entry = path.join(app, "assets/css/app.css")
  const isApp = existsSync(entry)
  const css = isApp ? inline(entry) : `@import "tailwindcss"; ${withLayer ? `@import "${path.resolve(app, "priv/static/lantern_ui_tailwind.css")}";` : ""}`
  const from = isApp ? path.dirname(entry) : createRequire(import.meta.url).resolve("tailwindcss/package.json")
  const roots = isApp
    ? [...css.matchAll(/^@source "([^"]+)"/gm)].map((m) => path.join(from, m[1])).filter((root) => !root.includes("/deps/"))
    : ["lib", "docs/scale.md", "README.md", "skills"].map((root) => path.join(app, root))
  const texts = new Map(roots.flatMap(walk).map((file) => [file, read(file)]))
  const imported = isApp
    ? [...css.matchAll(/@import "([^"]*\/deps\/[^"]+)"/g)].map((m) => read(path.join(from, m[1])))
    : [read(path.join(app, "priv/static/lantern_ui.css"))]
  if (withLayer) imported.push(read(new URL("../../priv/static/lantern_ui_tailwind.css", import.meta.url)))
  const theme = read(new URL("../../priv/static/lantern_ui_theme.css", import.meta.url))

  const count = {}
  for (const [file, content] of texts) {
    const found = file.endsWith(".css")
      ? [...content.matchAll(/@apply ([^;]+);/g)].flatMap((m) => m[1].split(/\s+/))
      : new Scanner({}).getCandidatesWithPositions({ content, extension: path.extname(file).slice(1) }).map((c) => c.candidate)
    for (const c of found) count[c] = (count[c] ?? 0) + 1
  }
  const all = [...texts.values(), ...imported]
  const plain = new Set(all.flatMap((text) => [...text.matchAll(/^\s*\.([a-z][\w-]+)/gm)].map((m) => m[1])))
  const candidates = Object.keys(count).filter((c) => FAMILY.test(base(c)))
  const design = await load(css, { base: isApp ? from : path.dirname(from) })
  design.candidatesToCss(candidates).forEach((rule, i) => {
    if (!rule && !plain.has(base(candidates[i]))) add(utilities, base(candidates[i]), name, count[candidates[i]])
  })

  const defined = new Set([...all, theme].flatMap(definitions))
  for (const text of texts.values())
    for (const [, variable, fallback] of text.matchAll(/(?:var\(\s*|-\()(--[\w-]+)(\s*,)?/g))
      if (!fallback && !defined.has(variable)) add(variables, variable, name, 1)
}

for (const [title, table] of [["Utilities", utilities], ["CSS variables without a fallback", variables]]) {
  console.log(`## ${title}`)
  for (const key of Object.keys(table).sort()) {
    const uses = Object.entries(table[key])
    console.log(key.padEnd(34), String(uses.reduce((sum, [, n]) => sum + n, 0)).padStart(5), "", uses.map(([app, n]) => `${app}:${n}`).join(" "))
  }
}
