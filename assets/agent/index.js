// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as automationSentence from "./automation_sentence.js"
import * as fineTuneCard from "./fine_tune_card.js"
import * as parts from "./parts.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream } = parts

export { parts }
export default { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream, ...automationSentence, ...fineTuneCard }
