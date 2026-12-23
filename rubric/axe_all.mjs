// A5: critical and serious axe findings on every docs page of the demo, in light and dark.
// usage: node rubric/axe_all.mjs <demo URL> [end of a path], with BROWSER=webkit|firefox for another engine
import { readFileSync } from "node:fs"
import { createRequire } from "node:module"
import { everyPage } from "./pages.mjs"

const axe = readFileSync(createRequire(import.meta.url).resolve("axe-core/axe.min.js"), "utf8")
const known = readFileSync(new URL("../test/known_failures/axe.txt", import.meta.url), "utf8").split("\n").filter((line) => line && !line.startsWith("#"))

const findings = []
const paths = await everyPage(/^\/(components|docs)\/./, ["light", "dark"], { width: 1280, height: 900 }, async (page, path, scheme) => {
  await page.evaluate(axe)
  const violations = await page.evaluate(async () => {
    const { violations } = await window.axe.run(document, { resultTypes: ["violations"] })
    return violations
      .filter(({ impact }) => impact === "critical" || impact === "serious")
      .map(({ id, nodes }) => ({ id, targets: nodes.map((node) => node.target.join(" ")) }))
  })
  for (const { id, targets } of violations) findings.push({ key: `${path} ${scheme} ${id}`, targets })
})

findings.sort((a, b) => a.key.localeCompare(b.key))
for (const { key, targets } of findings)
  console.log(`${known.includes(key) ? "known" : "NEW"} ${key}: ${targets.length} (${targets.slice(0, 2).join(" | ")})`)
const added = findings.filter(({ key }) => !known.includes(key))
const fixed = known.filter((key) => !findings.some((finding) => finding.key === key))
if (fixed.length) console.log(`fixed, delete from test/known_failures/axe.txt:\n${fixed.join("\n")}`)
console.log(`A5 ${paths.length} pages, ${paths.length * 2} runs, ${findings.length} findings (${added.length} new, ${fixed.length} fixed) -> ${findings.length ? "no" : "yes"}`)
process.exitCode = added.length || fixed.length ? 1 : 0
