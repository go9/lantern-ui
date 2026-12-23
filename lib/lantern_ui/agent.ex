defmodule LanternUI.Agent do
  @moduledoc """
  Components for apps where people work with an AI agent: what it is doing, what it asks,
  what it changed. An optional part of Lantern with its own CSS and JavaScript.

  Import the CSS after Lantern's own:

      @import "../../deps/lantern_ui/priv/static/lantern_ui_agent.css";

  Add the hooks to Lantern's:

      import LanternHooks from "../../deps/lantern_ui/priv/static/lantern_ui_hooks.js"
      import AgentHooks from "../../deps/lantern_ui/priv/static/lantern_ui_agent.js"
      // hooks: {...LanternHooks, ...AgentHooks}

  And the components below `use LanternUI`, with `only:` and `except:` as there. An app that has a
  function of the same name leaves that one out:

      use LanternUI.Agent
      # or, when your app has its own sidebar_nav/1
      use LanternUI.Agent, except: [sidebar_nav: 1]

  Your LiveView owns the data and the state. A component draws them and animates each change.

  The colors are those of your theme. With `lantern_ui_preset_beautiful.css` imported after the
  CSS above, `data-lantern-theme="beautiful"` on `<html>`, or on any element, gives all of Lantern
  inside it the look these components were designed with: colors, corners, shadows, type and
  control sizes. Dark follows the `.dark` class, not the system. It asks for the fonts Inter and
  JetBrains Mono, which your app has to load, and uses yours without.
  """

  # One line per component, in alphabetical order. Names must differ from LanternUI's.
  @components %{
    agent_ask: LanternUI.Agent.AgentAsk,
    agent_avatar: LanternUI.Agent.AgentAvatar,
    agent_screen: LanternUI.Agent.AgentScreen,
    approval_card: LanternUI.Agent.ApprovalCard,
    approval_expired: LanternUI.Agent.ApprovalExpired,
    automation_sentence: LanternUI.Agent.AutomationSentence,
    chat: LanternUI.Agent.Chat,
    code_block: LanternUI.Agent.CodeBlock,
    context_cards: LanternUI.Agent.ContextCards,
    credential_setup: LanternUI.Agent.CredentialSetup,
    diff_table: LanternUI.Agent.DiffTable,
    filter_table: LanternUI.Agent.FilterTable,
    fine_tune_card: LanternUI.Agent.FineTuneCard,
    flowchart: LanternUI.Agent.Flowchart,
    insight_cards: LanternUI.Agent.InsightCards,
    loading_state: LanternUI.Agent.LoadingState,
    prompt_bar: LanternUI.Agent.PromptBar,
    recommendation_card: LanternUI.Agent.RecommendationCard,
    records_table: LanternUI.Agent.RecordsTable,
    search: LanternUI.Agent.Search,
    selection_actions: LanternUI.Agent.SelectionActions,
    sidebar_nav: LanternUI.Agent.SidebarNav,
    streaming_text: LanternUI.Agent.StreamingText,
    task_plan: LanternUI.Agent.TaskPlan,
    task_rows: LanternUI.Agent.TaskRows,
    text: LanternUI.Agent.Text,
    thinking: LanternUI.Agent.Thinking,
    tool_chips: LanternUI.Agent.ToolChips
  }

  @doc false
  def __components__, do: @components

  defmacro __using__(opts), do: LanternUI.__imports__(@components, opts)
end
