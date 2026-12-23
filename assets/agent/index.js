// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as parts from "./parts.js"
import { LanternAgentInsights, LanternAgentScrub, LanternAgentSplit } from "./insight_cards.js"
import { LanternAgentRecords } from "./records_table.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream } = parts

export { parts }
export default {
  LanternAgentTimer,
  LanternAgentHeight,
  LanternAgentGlide,
  LanternAgentStream,
  LanternAgentInsights,
  LanternAgentScrub,
  LanternAgentSplit,
  LanternAgentRecords,
}
