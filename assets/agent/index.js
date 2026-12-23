// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as parts from "./parts.js"
import { LanternAgentSelection } from "./selection_actions.js"
import { LanternAgentAnswer, LanternAgentSent } from "./streaming_text.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream, LanternAgentCopy, LanternAgentWidth } = parts

export { parts }
export default {
  LanternAgentTimer,
  LanternAgentHeight,
  LanternAgentGlide,
  LanternAgentStream,
  LanternAgentCopy,
  LanternAgentWidth,
  LanternAgentSelection,
  LanternAgentAnswer,
  LanternAgentSent,
}
