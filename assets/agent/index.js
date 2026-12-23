// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as parts from "./parts.js"
import * as prompt from "./prompt_bar.js"
import * as search from "./search.js"
import * as sidebar from "./sidebar_nav.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream } = parts

export { parts }
export default {
  LanternAgentTimer,
  LanternAgentHeight,
  LanternAgentGlide,
  LanternAgentStream,
  ...prompt,
  ...search,
  ...sidebar,
}
