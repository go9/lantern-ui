defmodule LanternUI.Components.Gantt do
  @moduledoc """
  `gantt/1` shows what ran when: rows of bars on one time axis that people zoom and move.

  For the steps of one thing, such as the calls of a request, `waterfall/1` is enough. For events
  without a length use `timeline/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Button
  import LanternUI.Components.Icon
  import LanternUI.Components.Popover
  import LanternUI.Components.Skeleton

  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @ranges [{"6h", 6}, {"1d", 24}, {"7d", 168}, {"30d", 720}]

  @doc """
  The chart, with a `gantt_row/1` for each line. Every time in it is a `DateTime`.

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest}>
        <.gantt_row
          :for={job <- @jobs}
          from={@oldest}
          id={job.id}
          title={job.name}
          bars={[%{from: job.started_at, to: job.finished_at, color: "success", label: job.name}]}
        />
        <:empty>Nothing has run yet.</:empty>
      </.gantt>

  The browser owns the part of time on screen, so zooming and moving ask nothing of the server,
  and a patch leaves it alone. People zoom with the buttons, `+`, `-` and `0`, a pinch, or ⌘ or
  Ctrl and the wheel, and drag to move. Give it a height, and its rows scroll below the axis.

  With a long history, load a part of it. `on_range` gets `%{"from" => iso8601, "to" => iso8601}`
  when people come near the end of `loaded`:

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest} loaded={{@from, @to}} on_range="load">
        <.gantt_row from={@oldest} id="import" title="Import" bars={@bars} />
      </.gantt>

  `marks` draw the whole history in a small map above the rows, and `:legend` explains the bars
  behind a question mark. With `show_legend` they are also explained below the rows:

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest} marks={[%{at: @oldest, color: "danger"}]}>
        <.gantt_row from={@oldest} id="import" title="Import" bars={@bars} />
        <:actions><.button size="sm">Only failed</.button></:actions>
        <:legend color="success">Done</:legend>
        <:legend color="primary" variant="striped">Waiting for a worker</:legend>
      </.gantt>

  While the first rows are read, `loading` holds the place of that many, with the map and the axis
  above them, so that nothing moves when they come. `from` may still change then:

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest || @week_ago} loading={!@jobs && 12} />

  Before anything has run there is no time to show. `timeless` leaves it out, with all that is there
  for it: the rows take the whole width, and above them are only your `:actions`. Once there is a
  bar, the same chart shows its time:

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest || @now} timeless={!@oldest}>
        <.gantt_row from={@oldest || @now} id="connect" title="Connect a repository">
          <:actions><.button size="xs">Connect</.button></:actions>
        </.gantt_row>
      </.gantt>
  """
  attr(:id, :string, required: true, doc: "DOM id.")

  attr(:label, :string,
    required: true,
    doc: "Name of the chart, shown above the names of the rows."
  )

  attr(:now, :any, required: true, doc: "The time on the server. A bar without `to` ends here.")

  attr(:from, :any,
    required: true,
    doc: "Where the history starts. Keep it the same between patches."
  )

  attr(:start_at, :any,
    default: nil,
    doc: "Start of the part that shows at first. A day before `now` without it."
  )

  attr(:loaded, :any, default: nil, doc: "`{from, to}` of the bars that are here.")

  attr(:on_range, :any,
    default: nil,
    doc: "Event with `from` and `to` when people look beyond `loaded`, which it needs."
  )

  attr(:marks, :list,
    default: [],
    doc: "For the map of the whole history: maps with `at` and maybe a `color`."
  )

  attr(:loading, :any, default: nil, doc: "How many rows to hold a place for, instead of rows.")

  attr(:timeless, :boolean,
    default: false,
    doc: "Only the names, over the whole width: no bars, axis, map, legend or zoom."
  )

  attr(:show_legend, :boolean,
    default: false,
    doc: "Also keeps what the bars mean in view, below the rows, where the chart is wide enough."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, and `phx-target` for `on_range`.")
  slot(:inner_block, doc: "The rows.")
  slot(:actions, doc: "Before the zoom buttons, such as filters.")

  slot :legend, doc: "What a kind of bar means, behind a button with a question mark." do
    attr(:color, :string, doc: "The color of the bar.")
    attr(:variant, :string, doc: "The variant of the bar, or `pin`.")
  end

  slot(:empty, doc: "Shown while there are no rows.")

  def gantt(assigns) do
    %{now: now, from: from} = assigns

    if assigns.on_range && !assigns.loaded,
      do: raise(ArgumentError, "gantt: `on_range` needs `loaded`, or it is never sent")

    start = assigns.start_at || DateTime.add(now, -1, :day)
    start = Enum.max([start, from], DateTime)
    span = max(DateTime.diff(now, start), 600) * 1.04

    assigns =
      assign(assigns,
        ranges: @ranges,
        marks: assigns.marks || [],
        style: "--a:#{seconds(start, from)};--s:#{round(span)};--now:#{seconds(now, from)}",
        history: max(DateTime.diff(now, from), 1)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-gantt", @class])}
      role="group"
      aria-label={@label}
      aria-busy={@loading && "true"}
      phx-hook="LanternGantt"
      phx-mounted={JS.ignore_attributes("style")}
      data-timeless={@timeless}
      data-start={@start_at && seconds(@start_at, @from)}
      data-epoch={DateTime.to_unix(@from)}
      data-now={seconds(@now, @from)}
      data-loaded-from={@loaded && seconds(elem(@loaded, 0), @from)}
      data-loaded-to={@loaded && seconds(elem(@loaded, 1), @from)}
      data-on-range={@on_range}
      data-now-text={Shared.translate("now")}
      data-zoom-text={Shared.translate("zoom in")}
      style={@style}
      {@rest}
    >
      <div :if={!@timeless || @actions != []} class="lui-gantt-bar-top">
        <div class="lui-gantt-actions">{render_slot(@actions)}</div>
        <div
          :if={!@timeless}
          role="group"
          aria-label={Shared.translate("Time range")}
          class="lui-gantt-zoom"
        >
          <%!-- On a phone, instead of the buttons. --%>
          <select class="lui-gantt-range" aria-label={Shared.translate("Time range")}>
            <option hidden value="other"></option>
            <option :for={{text, hours} <- @ranges} value={hours}>{text}</option>
            <option value="out">{Shared.translate("More time")}</option>
            <option value="in">{Shared.translate("Less time")}</option>
            <option value="fit">{Shared.translate("Fit")}</option>
          </select>
          <span class="lui-gantt-ranges">
            <.button
              :for={{text, hours} <- @ranges}
              size="xs"
              variant="ghost"
              pressed={false}
              data-hours={hours}
              phx-mounted={JS.ignore_attributes("aria-pressed")}
            >{text}</.button>
          </span>
          <.button size="icon-xs" variant="ghost" label={Shared.translate("Zoom out")} data-zoom="out">
            <.icon name="minus" />
          </.button>
          <.button size="icon-xs" variant="ghost" label={Shared.translate("Zoom in")} data-zoom="in">
            <.icon name="plus" />
          </.button>
          <.button size="xs" variant="ghost" data-zoom="fit">{Shared.translate("Fit")}</.button>
          <.popover id={"#{@id}-legend"} placement="bottom-end">
            <.button size="icon-xs" variant="ghost" label={Shared.translate("What the marks mean")}>
              <.icon name="question-mark-circle" />
            </.button>
            <:content>
              <Shared.legend class="lui-gantt-legend" legend={@legend}>
                {Shared.translate("Pinch, or hold ⌘ or Ctrl and scroll, to zoom. Drag to move.")}
              </Shared.legend>
            </:content>
          </.popover>
        </div>
      </div>
      <div
        :if={!@timeless && (@marks != [] || @loading)}
        id={"#{@id}-map"}
        class="lui-gantt-map"
        role="slider"
        tabindex="0"
        aria-label={Shared.translate("Part of the history on screen")}
        aria-valuemin="0"
        aria-valuemax="100"
        aria-valuenow="0"
        phx-mounted={JS.ignore_attributes(["aria-valuenow", "aria-valuetext"])}
      >
        <i
          :for={mark <- @marks}
          data-color={mark[:color]}
          style={"left:#{percent(mark.at, @from, @history)}%"}
        ></i>
        <b :if={!@loading}></b>
      </div>
      <div :if={!@timeless} class="lui-gantt-axis">
        <span class="lui-gantt-head" aria-hidden="true">{@label}</span>
        <div id={"#{@id}-axis"} phx-update="ignore" aria-hidden="true"></div>
      </div>
      <ul class="lui-gantt-rows">
        <li :for={_ <- 1..(@loading || 0)//1} class="lui-gantt-row" aria-hidden="true">
          <div class="lui-gantt-head">
            <div class="lui-gantt-name">
              <.skeleton variant="text" style="width:60%" />
              <div class="lui-gantt-status"><.skeleton variant="text" style="width:40%" /></div>
            </div>
          </div>
          <div class="lui-gantt-track"></div>
        </li>
        {if !@loading, do: render_slot(@inner_block)}
      </ul>
      <div :if={@empty != []} class="lui-gantt-empty">{render_slot(@empty)}</div>
      <Shared.legend
        :if={!@timeless && @show_legend && Enum.any?(@legend, &(&1[:variant] != "pin"))}
        class="lui-gantt-key"
        legend={Enum.reject(@legend, &(&1[:variant] == "pin"))}
      />
      <div
        id={"#{@id}-tip"}
        class="lui-tooltip lui-gantt-tip"
        role="tooltip"
        popover="manual"
        phx-update="ignore"
      >
      </div>
    </div>
    """
  end

  @doc """
  One line: its name at the left, and its bars and pins on the time axis.

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest}>
        <.gantt_row from={@oldest} id="nightly" title="Nightly" open={@open?} on_toggle="toggle">
          <:status>2 of 3 done</:status>
        </.gantt_row>
        <.gantt_row
          :if={@open?}
          from={@oldest}
          id="import"
          title="Import"
          navigate="/jobs/import"
          depth={1}
          bars={[
            %{
              from: @oldest,
              to: nil,
              label: "Import, running",
              tip: "Import\\nrunning since 14:02",
              color: "primary",
              live: true,
              navigate: "/jobs/import",
              parts: [%{label: "Read", from: @oldest}, %{label: "Write", from: @now}]
            }
          ]}
          pins={[%{at: @now, count: 2, label: "2 errors", navigate: "/jobs/import#errors"}]}
        />
      </.gantt>

  A bar is a map with `from`, `to` (`nil` while it goes on) and a `label` for screen readers, and
  maybe:

    * `color`: `neutral`, `primary`, `accent`, `info`, `success`, `warning` or `danger`
    * `variant`: `solid`, `soft`, `striped` or `outline`
    * `live`: it pulses
    * `size`: `sm` is a thin line
    * `tip`: text on hover and focus, one line or several
    * `parts`: maps with a `label` and a `from`; a name hides when there is no room for it
    * `navigate`, `patch` or `href`

  A pin marks a point that needs somebody: `at`, `count`, `label`, maybe a `color`, and the same
  links. Pins that would overlap become one, which zooms in.

  When all bars of a row ended before the time on screen, a button there says how long ago, and
  goes back to them. `earlier_label` gives it other words.

  A row can hold what somebody has to decide: a button in the row, and in the one that is open its
  question. The server says which one that is. The name of a row with `on_open` is pressed to open
  it. The open row has `:content`, its `:actions` go below that, and without bars it takes the
  whole width:

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest}>
        <.gantt_heading id="yours" open on_toggle="fold">Needs you</.gantt_heading>
        <.gantt_row :for={job <- @waiting} from={@oldest} id={job.id} title={job.name} on_open="open">
          <:leading><.status_glyph status="waiting" /></:leading>
          <:note>{job.project}</:note>
          <:status>May it start?</:status>
          <:content :if={job.id == @open_id}>May it start? It changes the prices of all orders.</:content>
          <:actions><.button size="xs">Let it start</.button></:actions>
        </.gantt_row>
      </.gantt>

  Where a press takes away what had the focus, the open row gets it.
  """
  attr(:from, :any, required: true, doc: "Where the history starts, the same as for `gantt/1`.")
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:title, :string, required: true, doc: "Name of the row. It ends in … when too long.")
  attr(:bars, :list, default: [], doc: "The bars, see above.")
  attr(:pins, :list, default: [], doc: "The pins, see above.")
  attr(:depth, :integer, default: 0, doc: "How far its name is indented: 0 or 1.")
  attr(:muted, :boolean, default: false, doc: "A quiet name, for a line that sums up others.")

  attr(:open, :boolean,
    default: nil,
    doc:
      "Whether the rows below it show. It gets a button to open and close it, which `nil` leaves out."
  )

  attr(:on_toggle, :any,
    default: nil,
    doc: "Event or `JS` command of that button. Gets the `id`."
  )

  attr(:on_open, :any,
    default: nil,
    doc:
      "Event or `JS` command when somebody presses the name to see the `:content`. Gets the `id`."
  )

  attr(:earlier_label, :string,
    default: nil,
    doc: "Text of the button that goes back to bars from before the time on screen."
  )

  attr(:navigate, :string, default: nil, doc: "Where the name goes: another LiveView.")
  attr(:patch, :string, default: nil, doc: "Or a change of the URL of this one.")
  attr(:href, :string, default: nil, doc: "Or a page to load.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, and `phx-target` for `on_toggle` and `on_open`.")
  slot(:leading, doc: "Before the name, such as a `status_glyph`.")
  slot(:note, doc: "Muted text after the name on the same line. A phone has no room for it.")
  slot(:status, doc: "A line under the name.")
  slot(:content, doc: "The row is open: what it says or asks, under its whole name.")
  slot(:actions, doc: "Buttons in the row. Below the `:content` when it is open.")
  slot(:trailing, doc: "At the end of the name, such as a link, a badge or a menu.")

  def gantt_row(assigns) do
    assigns = assign(assigns, :to, Map.take(assigns, [:navigate, :patch, :href]))

    ~H"""
    <li
      id={@id}
      class={Class.merge(["lui-gantt-row", @class])}
      data-depth={@depth}
      data-open={@content != []}
      data-wide={wide?(@content, @bars, @pins)}
      {@rest}
    >
      <div class="lui-gantt-head">
        <.button
          :if={!is_nil(@open)}
          size="icon-xs"
          variant="ghost"
          label={Shared.translate("Rows of %{name}", name: @title)}
          aria-expanded={to_string(@open)}
          phx-click={@on_toggle}
          phx-value-id={@id}
          phx-target={@rest[:"phx-target"]}
        >
          <.icon name="chevron-right" />
        </.button>
        <span :if={@leading != []} class="lui-gantt-leading">{render_slot(@leading)}</span>
        <div class="lui-gantt-name" data-muted={@muted} data-strong={!is_nil(@open)}>
          <div class="lui-gantt-title">
            <button
              :if={press?(@on_open, @content)}
              type="button"
              title={@title}
              aria-expanded="false"
              phx-click={@on_open}
              phx-value-id={@id}
              phx-target={@rest[:"phx-target"]}
            >{@title}</button>
            <.link :if={!press?(@on_open, @content) && linked?(@to)} title={@title} {@to}>{@title}</.link>
            <span
              :if={!press?(@on_open, @content) && !linked?(@to)}
              title={@title}
              tabindex={@content != [] && "-1"}
            >{@title}</span>
            <small :if={@note != []}>{render_slot(@note)}</small>
          </div>
          <div :if={@content != []} class="lui-gantt-content">{render_slot(@content)}</div>
          <div :if={@status != []} class="lui-gantt-status">{render_slot(@status)}</div>
          <div :if={@content != [] && @actions != []} class="lui-gantt-actions">
            {render_slot(@actions)}
          </div>
        </div>
        <div :if={@content == [] && @actions != []} class="lui-gantt-actions">
          {render_slot(@actions)}
        </div>
        <div :if={@trailing != []} class="lui-gantt-trailing">{render_slot(@trailing)}</div>
      </div>
      <div :if={!wide?(@content, @bars, @pins)} class="lui-gantt-track" data-part="track">
        <.bar :for={bar <- @bars || []} bar={bar} from={@from} />
        <.pin :for={pin <- @pins || []} pin={pin} from={@from} />
        <button
          :if={last(@bars, @from)}
          type="button"
          class="lui-gantt-ago"
          data-last={last(@bars, @from)}
          hidden
        >{@earlier_label}</button>
      </div>
    </li>
    """
  end

  # These are worked out in the template: what is assigned here counts as changed in every row.
  defp press?(on_open, content), do: on_open && content == []
  defp wide?(content, bars, pins), do: content != [] and bars in [nil, []] and pins in [nil, []]

  # The end of the last bar, when none goes on.
  defp last(bars, from) when bars not in [nil, []] do
    if Enum.all?(bars, & &1[:to]),
      do: bars |> Enum.map(& &1.to) |> Enum.max(DateTime) |> seconds(from)
  end

  defp last(_bars, _from), do: nil

  @doc """
  A heading between rows.

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest}>
        <.gantt_heading>By hand</.gantt_heading>
        <.gantt_row from={@oldest} id="import" title="Import" bars={@bars} />
      </.gantt>

  With `open` it folds what is below it. Leave the rows out while it is closed:

      <.gantt id="jobs" label="Jobs" now={@now} from={@oldest}>
        <.gantt_heading id="done" open={@open?} on_toggle="fold">Done</.gantt_heading>
        <.gantt_row :if={@open?} from={@oldest} id="import" title="Import" bars={@bars} />
      </.gantt>
  """
  attr(:id, :string, default: nil, doc: "DOM id.")

  attr(:open, :boolean,
    default: nil,
    doc: "Whether the rows below it show. `nil` is a heading that does not fold."
  )

  attr(:on_toggle, :any, default: nil, doc: "Event or `JS` command of a press. Gets the `id`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, and `phx-target` for `on_toggle`.")
  slot(:inner_block, required: true, doc: "The words.")

  def gantt_heading(assigns) do
    ~H"""
    <li id={@id} class={Class.merge(["lui-gantt-heading", @class])} {@rest}>
      <button
        :if={!is_nil(@open)}
        type="button"
        aria-expanded={to_string(@open)}
        phx-click={@on_toggle}
        phx-value-id={@id}
        phx-target={@rest[:"phx-target"]}
      >
        <.icon name="chevron-right" />{render_slot(@inner_block)}
      </button>
      {if is_nil(@open), do: render_slot(@inner_block)}
    </li>
    """
  end

  attr(:bar, :map, required: true)
  attr(:from, :any, required: true)

  defp bar(assigns) do
    %{bar: bar, from: from} = assigns
    parts = bar[:parts] || []
    ends = parts |> Enum.drop(1) |> Enum.map(& &1.from) |> Kernel.++([bar[:to]])

    assigns =
      assign(assigns,
        parts:
          for({part, to} <- Enum.zip(parts, ends), do: {part.label, place(part.from, to, from)}),
        look: [
          class: "lui-gantt-bar",
          style: place(bar.from, bar[:to], from),
          draggable: "false",
          "aria-label": bar[:label],
          "data-color": bar[:color],
          "data-variant": bar[:variant],
          "data-size": bar[:size],
          "data-live": bar[:live] && "",
          "data-tip": bar[:tip]
        ],
        to: Map.take(bar, [:navigate, :patch, :href])
      )

    ~H"""
    <.link :if={linked?(@to)} {@look} {@to}><.part
      :for={{label, style} <- @parts}
      label={label}
      style={style}
    /></.link>
    <span :if={!linked?(@to)} role="img" tabindex={@bar[:tip] && "0"} {@look}><.part
      :for={{label, style} <- @parts}
      label={label}
      style={style}
    /></span>
    """
  end

  attr(:label, :string, required: true)
  attr(:style, :string, required: true)
  defp part(assigns), do: ~H"<span style={@style}><span>{@label}</span></span>"

  attr(:pin, :map, required: true)
  attr(:from, :any, required: true)

  defp pin(assigns) do
    assigns = assign(assigns, :to, Map.take(assigns.pin, [:navigate, :patch, :href]))

    ~H"""
    <.link
      class="lui-gantt-pin"
      style={"--f:#{seconds(@pin.at, @from)}"}
      draggable="false"
      aria-label={"#{@pin.label}, #{@pin[:count] || 1}"}
      data-label={@pin.label}
      data-color={@pin[:color] || "danger"}
      data-count={@pin[:count] || 1}
      {@to}
    ><.icon name="exclamation-triangle" /><span>{@pin[:count] || 1}</span></.link>
    """
  end

  defp linked?(to), do: Enum.any?(Map.values(to))

  # Seconds since the start of the history: a number in CSS keeps fewer digits than a Unix time has.
  defp seconds(at, from), do: DateTime.diff(at, from)

  defp place(at, nil, from), do: "--f:#{seconds(at, from)};--t:var(--now)"
  defp place(at, to, from), do: "--f:#{seconds(at, from)};--t:#{seconds(to, from)}"

  defp percent(at, from, history), do: Float.round(seconds(at, from) / history * 100, 2)
end
