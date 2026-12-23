// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as agentAsk from "./agent_ask.js"
import { LanternAgentAvatar } from "./agent_avatar.js"
import { LanternAgentScreen } from "./agent_screen.js"
import * as approvalCard from "./approval_card.js"
import * as approvalExpired from "./approval_expired.js"
import * as credentialSetup from "./credential_setup.js"
import { LanternAgentInsights, LanternAgentScrub, LanternAgentSplit } from "./insight_cards.js"
import * as parts from "./parts.js"
import { LanternAgentRecords } from "./records_table.js"
import { LanternAgentTaskPlan } from "./task_plan.js"
import { LanternAgentToolFile, LanternAgentTools } from "./tool_chips.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream } = parts

export { parts }
export default {
  LanternAgentTimer,
  LanternAgentHeight,
  LanternAgentGlide,
  LanternAgentStream,
  ...agentAsk,
  LanternAgentAvatar,
  LanternAgentScreen,
  ...approvalCard,
  ...approvalExpired,
  ...credentialSetup,
  LanternAgentInsights,
  LanternAgentScrub,
  LanternAgentSplit,
  LanternAgentRecords,
  LanternAgentTaskPlan,
  LanternAgentToolFile,
  LanternAgentTools,
}
