// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import * as agentAsk from "./agent_ask.js"
import * as approvalCard from "./approval_card.js"
import * as approvalExpired from "./approval_expired.js"
import * as credentialSetup from "./credential_setup.js"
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
  ...agentAsk,
  ...approvalCard,
  ...approvalExpired,
  ...credentialSetup,
  LanternAgentInsights,
  LanternAgentScrub,
  LanternAgentSplit,
  LanternAgentRecords,
}
