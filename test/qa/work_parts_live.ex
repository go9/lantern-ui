defmodule LanternUI.QA.WorkPartsLive do
  @moduledoc false
  # Work that agents do and people decide on: readings that filter, a chart with a question in its
  # rows, and a ticket with its steps and results. ?dark, ?loading, ?none (all zero), ?long, ?tree,
  # ?first (nothing has run, until "Approvals" is pressed).
  use Phoenix.LiveView
  use LanternUI

  @now ~U[2026-12-28 15:20:00Z]
  @steps ~w(Plan Implement Test Review Release)
  @readings [
    {"Needs you", :needs, "primary", "oldest 14d"},
    {"Stuck", :stuck, "danger", "oldest 14d"},
    {"Running now", :working, nil, "longest 20h"},
    {"Not moving", :next, nil, "open, nobody on it"},
    {"Done", :done, nil, "last one 4d ago"}
  ]
  @groups [
    {"Needs you", ~w(needs stuck)a},
    {"Running now", [:working]},
    {"Not moving", [:next]},
    {"Done", [:done]}
  ]
  @ages %{"n3" => "1d", "n4" => "1d", "n5" => "14d", "n6" => "10d"}
  @glyphs %{needs: "waiting", stuck: "failed", working: "working", next: "backlog", done: "done"}

  # {id, title, epic, state, step, says, why, press, bars: {from, to, color, variant} in hours ago}
  @rows [
    {"n1", "Choose a model for 3 agents", nil, :needs, nil, nil,
     "The auditor, builder and tester have none. Until they do, no new work can start in this project’s 4 epics.",
     "Use for all 3", []},
    {"n2", "Raise the budget of Tickets table", "Tickets table", :needs, nil,
     "Its $30 is used up, and the next run needs up to $25.",
     "Its $30 is used up, and the next run needs up to $25.", "Set amount", []},
    {"n3", "Column filters", "Tickets table", :needs, 0, "Let an agent start?",
     "The ticket is high risk, so it waits for a person’s yes.", "Let it start",
     [{26, 0, "primary", "outline"}]},
    {"n4", "Keyboard shortcuts for the sidebar", "Beta app shell", :needs, 0,
     "Let an agent start?", "The ticket is high risk, so it waits for a person’s yes.",
     "Let it start", [{25, 0, "primary", "outline"}]},
    {"n5", "Investigate cache layer", nil, :stuck, 1, "Its run failed.",
     "Trying again starts a new run.", "Try again", [{338, 336, "danger", "soft"}]},
    {"n6", "Document CSV export", nil, :stuck, 2, "Its run failed.",
     "Trying again starts a new run.", "Try again", [{243, 240, "danger", "soft"}]},
    {"w2", "Project board", "Team dashboard", :working, 1, "Implement, writing the change", nil,
     nil, [{12, 0, "info", nil}]},
    {"w1", "Table component", "Tickets table", :working, 1, "Implement, setting up", nil, nil,
     [{5, 0, "info", nil}]},
    {"w3", "Epic timeline", "Team dashboard", :working, 4, "Release, approved, merging", nil, nil,
     [{20, 1.5, "success", nil}, {1.5, 0, "info", "striped"}]},
    {"l1", "Live updates", "Team dashboard", :next, nil, "blocked by another ticket", nil, nil,
     [{22, 0, "info", "soft"}]},
    {"l2", "Org dashboard", "Team dashboard", :next, nil,
     "its work passed, but the ticket is still open", nil, nil, [{30, 23, "success", nil}]},
    {"l3", "Run trace page", "Team dashboard", :next, nil,
     "its contract changed after the last run", nil, nil, [{60, 54, "neutral", nil}]},
    {"d1", "Ship sidebar nav (485)", "Tickets table", :done, nil, nil, nil, nil,
     [{170, 163, "success", nil}]},
    {"d2", "Ship invoice PDF (475)", "Beta app shell", :done, nil, nil, nil, nil,
     [{150, 146, "success", nil}]}
  ]

  @first [
    {"n1", "Connect a repository", nil, :needs, nil, nil,
     "Agents write their changes there. Nothing can start without one.", "Connect", []},
    {"n2", "Choose a model for 3 agents", nil, :needs, nil,
     "The auditor, builder and tester have none.", "The auditor, builder and tester have none.",
     "Use for all 3", []}
  ]

  def mount(params, _session, socket) do
    rows = if params["none"], do: [], else: if(params["first"], do: @first, else: @rows)

    rows =
      if params["long"],
        do: Enum.map(rows, &put_elem(&1, 1, String.duplicate("x", 200))),
        else: rows

    {:ok,
     assign(socket,
       now: @now,
       from: ago(720),
       rows: rows,
       open: if(params["open"], do: params["open"], else: "n1"),
       filter: nil,
       closed: ["Done"],
       dark: params["dark"],
       loading: params["loading"],
       tree: params["tree"],
       first: params["first"],
       theme: params["theme"] || "ember",
       groups: @groups,
       readings: @readings,
       steps: @steps,
       glyphs: @glyphs,
       ages: @ages,
       n: 0
     )}
  end

  def handle_event("filter", %{"label" => label}, socket),
    do: {:noreply, assign(socket, filter: if(socket.assigns.filter != label, do: label))}

  def handle_event("open", %{"id" => id}, socket), do: {:noreply, assign(socket, open: id)}

  def handle_event("fold", %{"id" => "group-" <> name}, socket) do
    closed = socket.assigns.closed

    {:noreply,
     assign(socket, closed: if(name in closed, do: closed -- [name], else: [name | closed]))}
  end

  def handle_event("settle", %{"id" => id}, socket) do
    rows = Enum.reject(socket.assigns.rows, &(elem(&1, 0) == id))
    next = Enum.find(rows, &(elem(&1, 3) in ~w(needs stuck)a))
    {:noreply, assign(socket, rows: rows, open: next && elem(next, 0))}
  end

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :n, &(&1 + 1))}
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp ago(hours), do: DateTime.add(@now, -round(hours * 3600))
  defp count(rows, state), do: Enum.count(rows, &(elem(&1, 3) in List.wrap(state)))
  defp value(rows, :needs), do: count(rows, [:needs, :stuck])
  defp value(rows, state), do: count(rows, state)

  defp shown(rows, states, filter) do
    only = Enum.find_value(@readings, &(elem(&1, 0) == filter && elem(&1, 1)))
    only = if only == :needs, do: [:needs, :stuck], else: List.wrap(only)
    Enum.filter(rows, &(elem(&1, 3) in states and (only == [] or elem(&1, 3) in only)))
  end

  defp bars({_, title, _, _, _, _, _, _, bars}) do
    for {from, to, color, variant} <- bars,
        do: %{
          from: ago(from),
          to: if(to > 0, do: ago(to)),
          color: color,
          variant: variant,
          label: title,
          tip: title,
          href: "#run"
        }
  end

  defp color(:needs), do: "primary"
  defp color(:stuck), do: "danger"
  defp color(_), do: "info"

  attr(:step, :integer, required: true)
  attr(:state, :atom, required: true)

  defp strip(assigns) do
    assigns = assign(assigns, :steps, @steps)

    ~H"""
    <.progress size="xs" label={"Step #{@step + 1} of 5, #{Enum.at(@steps, @step)}"}>
      <:part
        :for={{name, i} <- Enum.with_index(@steps)}
        label={name}
        value={1}
        done={if i > @step, do: 0, else: 1}
        color={if i == @step, do: color(@state), else: "success"}
      />
    </.progress>
    """
  end

  def render(assigns) do
    ~H"""
    <style>
      .work { display: grid; gap: 1rem; padding: 1rem; background: var(--lantern-surface); color: var(--lantern-fg); font: var(--lantern-text)/1.4 var(--lantern-font); }
      .work .says { display: flex; align-items: center; gap: .625rem; }
      .work .says > span:not(.lui-progress-marks) { overflow: hidden; text-overflow: ellipsis; }
      .work .needs { color: var(--lantern-accent-text); }
      .work .says small { flex: none; font-size: inherit; }
      .work .stuck { color: var(--lantern-danger); }
      .work .find { margin-inline-start: auto; width: 10rem; }
      .work .ticket { display: grid; gap: 1rem; padding: 1rem; }
    </style>
    <div
      class={["work", if(@dark, do: "dark", else: "light")]}
      data-lantern-theme={@theme}
      data-lantern-density="compact"
      style="min-height: 100vh"
    >
      <.stat_grid id="readings" variant="strip" aria-label="Readings">
        <:stat
          label="New work"
          value={if @rows == [], do: "Can start", else: "Blocked"}
          description={if @rows == [], do: "every agent is set up", else: "2 things missing"}
          color={if @rows != [], do: "primary"}
          on_click="filter"
          pressed={@filter == "New work"}
        />
        <:stat
          :for={{label, state, color, description} <- @readings}
          label={label}
          value={value(@rows, state)}
          description={if value(@rows, state) > 0, do: description}
          color={color}
          on_click="filter"
          pressed={@filter == label}
        />
        <:stat
          label="Spent today"
          value={if @rows == [], do: "$0", else: "$12.40"}
          muted={@rows == []}
          description="alert at $25"
          progress={if @rows == [], do: 0, else: 50}
          navigate="/stats"
        />
      </.stat_grid>
      <.card flush>
        <.gantt
          id="board"
          label="Tickets"
          now={@now}
          from={@from}
          loading={@loading && 8}
          timeless={!!@first && @n == 0}
          marks={for row <- @rows, bar <- bars(row), do: %{at: bar.from, color: bar.color}}
        >
          <:actions>
            <.button size="xs" variant="ghost">By state <.icon name="chevron-down" /></.button>
            <.button size="xs" variant="ghost" phx-click="tick">Approvals 3</.button>
            <.input
              name="q"
              value=""
              type="search"
              size="sm"
              placeholder="Find a ticket"
              aria-label="Find a ticket"
              class="find"
            />
          </:actions>
          <%= for {name, states} <- @groups, rows = shown(@rows, states, @filter), rows != [] do %>
            <.gantt_heading id={"group-#{name}"} open={name not in @closed} on_toggle="fold">
              {name}
            </.gantt_heading>
            <.gantt_row
              :for={{id, title, epic, state, step, says, why, press, _} = row <- rows}
              :if={name not in @closed}
              id={id}
              from={@from}
              title={title}
              bars={bars(row)}
              on_open={why && "open"}
              href={if !why, do: "#ticket"}
              earlier_label={why && "Show run"}
            >
              <:leading><.status_glyph status={@glyphs[state]} /></:leading>
              <:note :if={epic}>{epic}</:note>
              <:content :if={why && id == @open}>{why}</:content>
              <:status :if={says && !(id == @open && !step)}>
                <span class="says">
                  <.strip :if={step} step={step} state={state} />
                  <span class={to_string(state)}>{says}</span>
                  <small :if={@ages[id]}>{@ages[id]}</small>
                </span>
              </:status>
              <:actions :if={press}>
                <.button
                  size="xs"
                  variant={if id == @open, do: "solid", else: "outline"}
                  color={if id == @open, do: "primary", else: "neutral"}
                  phx-click="settle"
                  phx-value-id={id}
                >{press}</.button>
                <.button :if={id == @open && id == "n1"} size="xs" variant="ghost">Choose one by one</.button>
              </:actions>
              <:trailing>
                <.button size="icon-xs" variant="ghost" label={"More for #{title}"}><.icon name="ellipsis-vertical" /></.button>
              </:trailing>
            </.gantt_row>
          <% end %>
          <.gantt_row
            :if={@tree}
            id="tree"
            from={@from}
            title="Team dashboard"
            href="#tree"
            open={@n > 0}
            on_toggle="tick"
            pins={[%{at: ago(3), count: 1, label: "1 error", href: "#pin"}]}
          />
          <.gantt_row
            :if={@rows != [] && !@filter && !@first}
            id="rest"
            from={@from}
            title="196 more"
            muted
            on_open="all"
          />
          <:legend color="info">Running</:legend>
          <:legend color="primary" variant="outline">Waits for a decision</:legend>
          <:empty>Nothing has run yet.</:empty>
        </.gantt>
      </.card>
      <.card flush>
        <div class="ticket">
          <.progress id="strip" label="Progress" legend="below" size="sm">
            <:part label="Plan" value={1} color="success" value_text="done" />
            <:part label="Implement" value={1} color="success" value_text="done" />
            <:part label="No tests" value={1} hollow value_text="skipped" />
            <:part label="Review" value={1} color="primary" value_text="waits for you" />
            <:part label="Release" value={1} done={0} value_text="not started" />
          </.progress>
          <.result_list id="results" label="What is known">
            <:result title="GitHub checks" status="done">3 passed</:result>
            <:result title="Changes" status="done">9 files, +412 −38</:result>
            <:result title="Tests" status="skipped">none ran</:result>
            <:result title="Visual check" status="failed">1 failed, 5 passed</:result>
            <:result title="One lane per task, in list order" status="done" claimed>
              Studio Mac says
            </:result>
            <:result title="Under 200 ms with 40 tasks" status="failed" claimed>
              Studio Mac says
            </:result>
          </.result_list>
          <.progress
            value={8}
            max={24}
            size="xs"
            color="success"
            label="8 of 24"
            style="width: 3.5rem"
          />
          <.button id="tick" size="xs" phx-click="tick">{@n}</.button>
        </div>
      </.card>
    </div>
    """
  end
end
