// The hooks of LanternUI.Agent from their source, without the loading on demand.
import { readdirSync } from "node:fs"

const dir = new URL("../../../assets/agent/", import.meta.url)
const files = readdirSync(dir).filter((file) => file.endsWith(".js") && file !== "index.js")
const modules = await Promise.all(files.map((file) => import(new URL(file, dir))))

export default Object.fromEntries(
  modules.flatMap((module) => Object.entries(module)).filter(([name]) => name.startsWith("LanternAgent")),
)
