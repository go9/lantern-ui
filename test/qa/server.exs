# Standalone QA host for the floating-panel matrix: a bare Phoenix endpoint
# with only lantern_ui's own CSS + hooks (no host app styles to blame).
#
#   MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs
#
# Then `node test/qa/run.mjs` (see test/qa/README.md).
Logger.configure(level: :warning)
Code.require_file("matrix_live.ex", __DIR__)
Code.require_file("charts_live.ex", __DIR__)
Code.require_file("stats_live.ex", __DIR__)
Code.require_file("kbd_live.ex", __DIR__)
Code.require_file("consistency_live.ex", __DIR__)
Code.require_file("regressions_live.ex", __DIR__)
Code.require_file("settings_live.ex", __DIR__)
Code.require_file("project_nav_live.ex", __DIR__)
Code.require_file("conversation_live.ex", __DIR__)
Code.require_file("trace_live.ex", __DIR__)
Code.require_file("tree_live.ex", __DIR__)
Code.require_file("index_primitives_live.ex", __DIR__)
Code.require_file("table_bands_live.ex", __DIR__)
Code.require_file("table_parts_live.ex", __DIR__)
Code.require_file("page_parts_live.ex", __DIR__)
Code.require_file("time_parts_live.ex", __DIR__)
Code.require_file("file_parts_live.ex", __DIR__)
Code.require_file("split_pane_live.ex", __DIR__)
Code.require_file("diff_viewer_live.ex", __DIR__)
Code.require_file("shadcn_preset_live.ex", __DIR__)
Code.require_file("money_live.ex", __DIR__)
Code.require_file("foundation_live.ex", __DIR__)
Code.require_file("patch_live.ex", __DIR__)
Code.require_file("forms_live.ex", __DIR__)
Code.require_file("navigation_live.ex", __DIR__)
Code.require_file("focus_live.ex", __DIR__)
Code.require_file("flow_canvas_live.ex", __DIR__)
Code.require_file("recipe_pages_live.ex", __DIR__)
Code.require_file("prompt_bar_live.ex", __DIR__)
Code.require_file("work_parts_live.ex", __DIR__)

defmodule LanternUI.QA.Layouts do
  use Phoenix.Component

  def root(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="en" data-lantern-density="compact">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="csrf-token" content={Plug.CSRFProtection.get_csrf_token()} />
        <title>QA matrix</title>
        <link rel="stylesheet" href="/lantern_ui_theme.css" />
        <link rel="stylesheet" href="/lantern_ui_preset_app.css" />
        <link rel="stylesheet" href="/lantern_ui.css" />
        <link rel="stylesheet" href="/lantern_ui_agent.css" />
        <link rel="stylesheet" href="/lantern_ui_preset_beautiful.css" />
        <link rel="stylesheet" href="/lantern_ui_preset_ember.css" />
        <style>
          body { margin: 0; background: var(--lantern-bg); color: var(--lantern-fg); font-family: var(--lantern-font); }
        </style>
        <script type="module">
          import { Socket } from "/js/phoenix.mjs"
          import { LiveSocket } from "/js/phoenix_live_view.esm.js"
          import Hooks from "/lantern_ui_hooks.js"
          import AgentHooks from "/lantern_ui_agent.js"
          const csrf = document.querySelector("meta[name=csrf-token]").content
          const ls = new LiveSocket("/live", Socket, { params: { _csrf_token: csrf }, hooks: { ...Hooks, ...AgentHooks, QaLock: { mounted() { this.pushEvent("lock", {}) } } } })
          ls.connect()
          window.liveSocket = ls
        </script>
      </head>
      <body>{@inner_content}</body>
    </html>
    """
  end
end

defmodule LanternUI.QA.Router do
  use Phoenix.Router
  import Phoenix.LiveView.Router

  pipeline :browser do
    # Without it the first render, over HTTP, does not see what is after the question mark.
    plug(:fetch_query_params)
    plug(:fetch_session)
    plug(:put_root_layout, html: {LanternUI.QA.Layouts, :root})
    plug(:protect_from_forgery)
  end

  scope "/" do
    pipe_through(:browser)
    live("/diff_viewer", LanternUI.QA.DiffViewerLive)
    live("/qa", LanternUI.QA.MatrixLive)
    live("/charts", LanternUI.QA.ChartsLive)
    live("/stats", LanternUI.QA.StatsLive)
    live("/kbd", LanternUI.QA.KbdLive)
    live("/consistency", LanternUI.QA.ConsistencyLive)
    live("/regressions", LanternUI.QA.RegressionsLive)
    live("/settings", LanternUI.QA.SettingsLive)
    live("/project_nav", LanternUI.QA.ProjectNavLive)
    live("/conversation", LanternUI.QA.ConversationLive)
    live("/trace", LanternUI.QA.TraceLive)
    live("/tree", LanternUI.QA.TreeLive)
    live("/index_primitives", LanternUI.QA.IndexPrimitivesLive)
    live("/table_bands", LanternUI.QA.TableBandsLive)
    live("/table_parts", LanternUI.QA.TablePartsLive)
    live("/page_parts", LanternUI.QA.PagePartsLive)
    live("/time_parts", LanternUI.QA.TimePartsLive)
    live("/file_parts", LanternUI.QA.FilePartsLive)
    live("/split_pane", LanternUI.QA.SplitPaneLive)
    live("/shadcn_preset", LanternUI.QA.ShadcnPresetLive)
    live("/money", LanternUI.QA.MoneyLive)
    live("/foundation", LanternUI.QA.FoundationLive)
    live("/patch", LanternUI.QA.PatchLive)
    live("/forms", LanternUI.QA.FormsLive)
    live("/navigation", LanternUI.QA.NavigationLive)
    live("/focus", LanternUI.QA.FocusLive)
    live("/flow_canvas", LanternUI.QA.FlowCanvasLive)
    live("/recipe_pages", LanternUI.QA.RecipePagesLive)
    live("/prompt_bar", LanternUI.QA.PromptBarLive)
    live("/work_parts", LanternUI.QA.WorkPartsLive)
  end
end

defmodule LanternUI.QA.Endpoint do
  use Phoenix.Endpoint, otp_app: :lantern_ui

  @session [store: :cookie, key: "_qa", signing_salt: "qa_salt_qa"]
  socket("/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session]])

  plug(Plug.Static, at: "/", from: Path.expand("../../priv/static", __DIR__), gzip: false)
  plug(Plug.Static, at: "/", from: __DIR__, only: ~w(file_parts.pdf))
  plug(Plug.Static, at: "/js", from: {:phoenix, "priv/static"}, only: ~w(phoenix.mjs))

  plug(Plug.Static,
    at: "/js",
    from: {:phoenix_live_view, "priv/static"},
    only: ~w(phoenix_live_view.esm.js)
  )

  plug(Plug.Session, @session)
  plug(LanternUI.QA.Router)
end

port = String.to_integer(System.get_env("PORT", "4013"))

Application.put_env(:lantern_ui, LanternUI.QA.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  http: [ip: {127, 0, 0, 1}, port: port],
  server: true,
  secret_key_base: String.duplicate("qa", 40),
  live_view: [signing_salt: "qa_lv_salt_qa"],
  pubsub_server: LanternUI.QA.PubSub,
  check_origin: false
)

children = [{Phoenix.PubSub, name: LanternUI.QA.PubSub}, LanternUI.QA.Endpoint]
{:ok, _} = Supervisor.start_link(children, strategy: :one_for_one)
IO.puts("QA matrix host on http://127.0.0.1:#{port}/qa?ctx=plain&cmp=select")
Process.sleep(:infinity)
