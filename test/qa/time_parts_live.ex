defmodule LanternUI.QA.TimePartsLive do
  @moduledoc false
  # A run in one line, its log with a bar on each line, its sums, and a chart with its legend.
  use Phoenix.LiveView
  use LanternUI

  @from ~U[2026-12-01 12:46:00Z]
  # {step, seconds, color}
  @steps [
    {"Set up", 90, "success"},
    {"Understand", 420, "success"},
    {"Write", 1145, "success"},
    {"Open PR", 20, "success"},
    {"Checks", 341, "danger"},
    {"Write again", 45, "success"},
    {"Checks again", 704, "success"}
  ]
  # {what, seconds, color, variant}
  @work [
    {"Clone", 90, "neutral", "outline"},
    {"Read", 120, "info", "soft"},
    {"Think", 700, "neutral", "soft"},
    {"mix test", 58, "danger", nil},
    {"mix test", 480, "info", nil},
    {"Think #{String.duplicate("x", 200)}", 227, "neutral", "soft"},
    {"CI failed", 341, "danger", nil},
    {"CI", 749, "info", "striped"}
  ]

  def mount(params, _session, socket) do
    {steps, to} = place(@steps)
    {work, _to} = place(@work)

    {:ok,
     assign(socket,
       from: @from,
       to: to,
       steps: steps,
       work: work,
       range: nil,
       n: 0,
       dark: params["dark"],
       long: params["long"],
       theme: params["theme"]
     )}
  end

  defp place(rows) do
    Enum.map_reduce(rows, @from, fn row, from ->
      to = DateTime.add(from, elem(row, 1))
      {{row, from, to}, to}
    end)
  end

  def handle_event("range", %{"from" => nil}, socket), do: {:noreply, assign(socket, range: nil)}

  def handle_event("range", %{"from" => from, "to" => to}, socket) do
    {:ok, from, _} = DateTime.from_iso8601(from)
    {:ok, to, _} = DateTime.from_iso8601(to)
    {:noreply, assign(socket, range: {from, to})}
  end

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :n, &(&1 + 1))}
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp share(at, from, to), do: DateTime.diff(at, from) / DateTime.diff(to, from) * 100
  defp took(s), do: "#{div(s, 60)}m #{rem(s, 60)}s"

  def render(assigns) do
    ~H"""
    <div
      class={if @dark, do: "dark", else: "light"}
      data-lantern-theme={@theme}
      style="display: grid; gap: 1.5rem; min-height: 100vh; padding: 1rem; background: var(--lantern-surface); color: var(--lantern-fg)"
    >
      <.button id="tick" size="xs" phx-click="tick">{@n}</.button>
      <.card>
        <.time_strip
          id="strip"
          label="The run in time"
          from={@from}
          to={@to}
          range={@range}
          on_range="range"
          steps={
            for {{name, s, color}, from, to} <- @steps,
                do: %{label: name, text: took(s), from: from, to: to, color: color}
          }
          bars={
            for {{what, s, color, variant}, from, to} <- @work,
                do: %{from: from, to: to, color: color, variant: variant, tip: "#{what}, #{took(s)}"}
          }
        >
          <:trailing color="warning">Your review <small>2h</small></:trailing>
          <:legend color="info" variant="striped">Checks on GitHub <b>17m 23s</b></:legend>
          <:legend color="neutral" variant="soft">Thinking <b>13m 24s</b></:legend>
          <:legend color="info">Commands <b>10m 35s</b></:legend>
          <:legend color="danger">Failed <b>2</b></:legend>
          <:legend :if={@long} color="info">{String.duplicate("x", 200)}</:legend>
        </.time_strip>
        <p id="part">{inspect(@range)}</p>
      </.card>
      <.card>
        <.time_strip
          id="still"
          label="Only to look at"
          axis={false}
          from={@from}
          to={@to}
          steps={
            for {{name, _s, color}, from, to} <- @steps,
                do: %{label: name, from: from, to: to, color: color}
          }
        />
      </.card>
      <.card flush>
        <.log_view id="log" label="Log" truncate>
          <.log_line
            :for={{{{what, s, color, variant}, from, to}, i} <- Enum.with_index(@work)}
            id={"line-#{i}"}
            at={from}
            text={what}
            meta={if i == 4, do: "1,204 ms · 3 retries", else: if(s > 60, do: took(s))}
            bar={
              %{
                left: share(from, @from, @to),
                width: share(to, @from, @to) - share(from, @from, @to),
                color: color,
                variant: variant
              }
            }
          >
            <:detail :if={i == 3}><pre>2 failed</pre></:detail>
          </.log_line>
        </.log_view>
      </.card>
      <div style="display: flex">
        <.log_view id="words" label="Not cut">
          <.log_line at={@from} text="Clone" meta="1m 30s" bar={%{left: 0, width: 9}} />
          <.log_line text={String.duplicate("x", 200)} meta="1h 20m 30s" bar={%{left: 9, width: 91}} />
          <.log_line>With <b>markup</b> {String.duplicate("and more ", 40)}</.log_line>
        </.log_view>
      </div>
      <.card>
        <div style="display: grid; gap: 0.75rem">
          <.meter value={17} max={17} color="info" variant="striped" label="Checks" />
          <.meter value={13} max={17} color="neutral" variant="soft" label="Thinking" />
          <.meter value={10} max={17} color="info" label="Commands" />
        </div>
      </.card>
      <.card flush>
        <.gantt id="chart" label="Jobs" now={@to} from={DateTime.add(@to, -2, :day)} show_legend>
          <.gantt_row
            id="import"
            from={DateTime.add(@to, -2, :day)}
            title="Import"
            bars={[
              %{
                from: DateTime.add(@to, -9, :hour),
                to: DateTime.add(@to, -6, :hour),
                color: "success",
                label: "Passed"
              },
              %{
                from: DateTime.add(@to, -2, :hour),
                to: nil,
                color: "info",
                variant: "striped",
                label: "Waits"
              }
            ]}
          />
          <:legend variant="pin" color="danger">Stuck</:legend>
          <:legend color="info">Running</:legend>
          <:legend color="info" variant="striped">Waiting for checks</:legend>
          <:legend color="info" variant="soft">Waiting</:legend>
          <:legend color="success">Passed</:legend>
        </.gantt>
      </.card>
    </div>
    """
  end
end
