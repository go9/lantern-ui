// The hooks of LanternUI.Agent, built into priv/static/lantern_ui_agent.js by `npm run build`.
import { lazyHook } from "../js/lazy.js"
import * as parts from "./parts.js"
import * as prompt from "./prompt_bar.js"
import * as search from "./search.js"
import * as sidebar from "./sidebar_nav.js"

const { LanternAgentTimer, LanternAgentHeight, LanternAgentGlide, LanternAgentStream, LanternAgentCopy, LanternAgentWidth } = parts

// The browser gets the script of a component when a page first shows it.
const lazy = (load, ...names) =>
  Object.fromEntries(names.map((name) => [name, lazyHook(() => load().then((m) => m[name]))]))

export { parts }
export default {
  LanternAgentTimer,
  LanternAgentHeight,
  LanternAgentGlide,
  LanternAgentStream,
  LanternAgentCopy,
  LanternAgentWidth,
  // One line per component, in alphabetical order.
  ...lazy(() => import("./agent_ask.js"), "LanternAgentAsk", "LanternAgentAsks"),
  ...lazy(() => import("./agent_avatar.js"), "LanternAgentAvatar"),
  ...lazy(() => import("./agent_screen.js"), "LanternAgentScreen"),
  ...lazy(() => import("./approval_card.js"), "LanternAgentApproval", "LanternAgentChoices"),
  ...lazy(() => import("./approval_expired.js"), "LanternAgentExpired"),
  ...lazy(() => import("./credential_setup.js"), "LanternAgentCredentials"),
  ...lazy(() => import("./insight_cards.js"), "LanternAgentInsights", "LanternAgentScrub", "LanternAgentSplit"),
  ...lazy(() => import("./records_table.js"), "LanternAgentRecords"),
  ...lazy(() => import("./selection_actions.js"), "LanternAgentSelection"),
  ...lazy(() => import("./streaming_text.js"), "LanternAgentAnswer", "LanternAgentSent"),
  ...lazy(() => import("./task_plan.js"), "LanternAgentTaskPlan"),
  ...lazy(() => import("./tool_chips.js"), "LanternAgentToolFile", "LanternAgentTools"),
  ...prompt,
  ...search,
  ...sidebar,
}
