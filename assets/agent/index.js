// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as parts from "./parts.js"
// One line per component, in alphabetical order.
import { LanternAgentAvatar } from "./agent_avatar.js"
import { LanternAgentScreen } from "./agent_screen.js"
import { LanternAgentTaskPlan } from "./task_plan.js"
import { LanternAgentToolFile, LanternAgentTools } from "./tool_chips.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream } = parts

export { parts }
export default {
  LanternAgentTimer,
  LanternAgentHeight,
  LanternAgentGlide,
  LanternAgentStream,
  LanternAgentAvatar,
  LanternAgentScreen,
  LanternAgentTaskPlan,
  LanternAgentToolFile,
  LanternAgentTools,
}
