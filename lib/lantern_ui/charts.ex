defmodule LanternUI.Charts do
  @moduledoc """
  Charts the server draws as SVG. The browser fits them to their container without measuring.

  `time_series_chart/1` draws lines, areas, bars and points, over time or by category.
  `sparkline/1` is the shape of a trend without axes, and `chart_card/1` puts a title and a number
  in front of a chart.

  A series takes the next color of the palette, `--lantern-chart-1` to `--lantern-chart-6`. Set
  those variables to use your own, or the `color` of one series.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Deprecated, Shared}
  alias LanternUI.Charts.Plot

  @types ~w(line area stacked_area bar stacked_bar points)
  @curves ~w(linear monotone step cardinal)
  @baselines ~w(zero auto)
  @orientations ~w(vertical horizontal)
  @variants ~w(default hero)
  @data_tables ~w(hidden disclosure)

  @doc """
  Lines, areas, bars or points, for one series or several.

      <.time_series_chart
        aria_label="Orders and refunds per day"
        series={[
          %{id: "orders", label: "Orders", points: [%{x: ~D[2026-12-01], y: 31}, %{x: ~D[2026-12-02], y: 28}]},
          %{id: "refunds", label: "Refunds", points: [%{x: ~D[2026-12-01], y: 2}, %{x: ~D[2026-12-02], y: 1}]}
        ]}
      />

  `x` is a date or time (a struct or ISO 8601 text, shown in UTC), a number or a category. All
  points of one chart use the same kind. A `y` of nil breaks the line; an `x` that a series does not have does not.

  Bars stand side by side, or on each other with `stacked_bar`. Long names read best on horizontal ones:

      <.time_series_chart
        type="bar"
        orientation="horizontal"
        value_format={:currency}
        aria_label="Revenue per region"
        series={[%{label: "Revenue", points: [%{x: "Europe", y: 5200}, %{x: "Asia", y: 3100}]}]}
      />

  A reader points at the chart, or moves through it with the arrow keys, to read the values. With
  `on_select`, a click or Enter sends them to the LiveView, or to the component in `phx-target`:

      <.time_series_chart id="sales" type="bar" series={@sales} on_select="open_day" aria_label="Sales per day" />

  The event has `%{"chart_id" => "sales", "x" => "2026-12-01", "values" => %{"orders" => 31}}`.
  """
  attr(:id, :string, default: nil, doc: "Generated when left out. Set it when you use events.")

  attr(:series, :list,
    default: [],
    doc: "`%{label, points: [%{x, y}]}` for each series, with an optional `id` and CSS `color`."
  )

  attr(:type, :string, default: "line", values: @types, doc: "How the series are drawn.")

  attr(:value_format, :any,
    default: :number,
    doc: "`:number`, `:currency` (dollars) or a function from a number to text."
  )

  attr(:height, :integer, default: 240, doc: "Height of the plot in pixels, without the labels.")

  attr(:curve, :string,
    default: "linear",
    values: @curves,
    doc: "Line between two points. `monotone` is smooth and never overshoots them."
  )

  attr(:baseline, :string,
    default: "zero",
    values: @baselines,
    doc:
      "`auto` fits the axis to the values, for prices that change little. Keep bars at `zero`; " <>
        "stacks always are."
  )

  attr(:orientation, :string,
    default: "vertical",
    values: @orientations,
    doc: "Direction of the bars. Other types ignore it."
  )

  attr(:visible_series, :list,
    default: nil,
    doc: "Ids of the series to show. The others keep their color for when they return."
  )

  attr(:comparison, :list,
    default: [],
    doc: "Series of an earlier period, drawn as dashed lines at the same `x`."
  )

  attr(:reference_lines, :list,
    default: [],
    doc: "Lines across the chart at a value, such as a target: `%{label, value}`."
  )

  attr(:annotations, :list,
    default: [],
    doc: "Lines that mark a moment, such as a release: `%{label, x}`."
  )

  attr(:highlight, :any,
    default: nil,
    doc: "The `x` whose bar has the main color, such as today."
  )

  attr(:glyphs, :boolean, default: false, doc: "Put a dot on every point of a line.")
  attr(:grid, :boolean, default: true, doc: "Show the grid lines.")
  attr(:axes, :boolean, default: true, doc: "Show the labels of both axes.")

  attr(:variant, :string,
    default: "default",
    values: @variants,
    doc: "`hero` is for the one chart at the top of a page: edge to edge, without axes."
  )

  attr(:data_table, :string,
    default: "hidden",
    values: @data_tables,
    doc: "The values as a table: for screen readers only, or also under a button for everyone."
  )

  attr(:empty, :string,
    default: nil,
    doc: "Shown when there is nothing to draw. Without it: `No data`."
  )

  attr(:aria_label, :string,
    default: nil,
    doc: "What the chart shows, for screen readers. Without it: `Chart`."
  )

  attr(:on_select, :string, default: nil, doc: "Event for a click, a tap or Enter on an `x`.")
  attr(:on_hover, :string, default: nil, doc: "Event when a reader rests on an `x`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(select_event hover_event width y_min),
    doc: "HTML and `phx-*` attributes for the outer element."
  )

  def time_series_chart(assigns) do
    assigns = assigns |> Shared.put_id(assigns.id, "chart") |> renamed()

    ~H"""
    <div
      id={@id}
      class={
        Class.merge([
          "lui-time-series-chart",
          one_of(:variant, @variant) == "hero" && "lui-time-series-chart--hero",
          @class
        ])
      }
      data-type={one_of(:type, @type)}
      data-on-select={@on_select}
      data-on-hover={@on_hover}
      style={"--lui-chart-height:#{@height || 240}px"}
      phx-hook="ChartInteraction"
      {@rest}
    >
      <.content
        id={@id}
        chart={
          Plot.chart(@series || [], @visible_series, @comparison || [], layout(@type), %{
            value_format: @value_format,
            curve: one_of(:curve, @curve),
            fit?: one_of(:baseline, @baseline) == "auto",
            horizontal?: one_of(:orientation, @orientation) == "horizontal",
            hero?: one_of(:variant, @variant) == "hero",
            glyphs?: @glyphs,
            reference_lines: @reference_lines || [],
            annotations: @annotations || [],
            highlight: @highlight,
            events?: !!(@on_select || @on_hover)
          })
        }
        label={@aria_label || Shared.translate("Chart")}
        hero={one_of(:variant, @variant) == "hero"}
        grid={@grid}
        axes={@axes}
        disclosure={one_of(:data_table, @data_table) == "disclosure"}
        empty={@empty || Shared.translate("No data")}
      />
    </div>
    """
  end

  @one_of %{
    type: @types,
    curve: @curves,
    baseline: @baselines,
    orientation: @orientations,
    variant: @variants,
    data_table: @data_tables
  }

  # Nil is the default, the first of them. 0.12 took atoms, and `:grouped_bar`.
  defp one_of(name, nil), do: hd(@one_of[name])
  defp one_of(:type, value) when value in [:grouped_bar, "grouped_bar"], do: "bar"

  defp one_of(name, value) do
    values = @one_of[name]

    if to_string(value) in values,
      do: to_string(value),
      else:
        raise(
          ArgumentError,
          "the #{name} of a time_series_chart is one of #{Enum.join(values, ", ")}, " <>
            "got: #{inspect(value)}"
        )
  end

  # An area is a line that the CSS fills.
  defp layout(type) do
    type = one_of(:type, type)
    if type == "area", do: "line", else: type
  end

  # What 0.12 had and `:rest` still takes.
  defp renamed(assigns) do
    {old, rest} = Map.split(assigns.rest, [:select_event, :hover_event, :width, :y_min])

    Deprecated.warn_attrs(:time_series_chart, old,
      select_event: "on_select",
      hover_event: "on_hover",
      width: "a width on its container, which the chart fills",
      y_min: ~s|baseline="auto", which fits the axis to the values|
    )

    Map.merge(assigns, %{
      rest: rest,
      on_select: assigns.on_select || old[:select_event],
      on_hover: assigns.on_hover || old[:hover_event]
    })
  end

  defp content(%{chart: nil} = assigns) do
    ~H"""
    <div class="lui-time-series-chart__empty">{@empty}</div>
    """
  end

  defp content(assigns) do
    ~H"""
    <.plot
      id={@id}
      plot={@chart}
      label={@label}
      hero={@hero}
      grid={@grid && !@hero}
      axes={@axes && !@hero}
    />
    <div :if={!@hero && length(@chart.groups) > 1} class="lui-time-series-chart__legend">
      <button
        :for={group <- @chart.groups}
        type="button"
        class="lui-time-series-chart__legend-item"
        data-part="toggle"
        value={group.key}
        aria-pressed="true"
      >
        <i style={color(group)} data-comparison={group.comparison?}></i>{group.label}
      </button>
    </div>
    <details :if={@disclosure} class="lui-time-series-chart__table">
      <summary>Show the values</summary>
      <.table chart={@chart} label={@label} />
    </details>
    <%!-- A table ignores a 1px size and keeps its full height, so a box around it hides it. --%>
    <div :if={!@disclosure} class="lui-sr-only"><.table chart={@chart} label={@label} /></div>
    """
  end

  # The labels of the left axis share one cell in the CSS, so the longest one sets its width. Those
  # below need `--lui-chart-room` each: when they do not all have it only half of them stay, and then
  # a quarter.
  #
  # The plot is a slider over its x values: one tab stop, moved by the arrow keys, that says the
  # values at each place. The hook moves it and shows the overlay.
  defp plot(%{plot: plot} = assigns) do
    {left, below} =
      if plot.horizontal?,
        do: {plot.x_ticks, plot.value_ticks},
        else: {plot.value_ticks, plot.x_ticks}

    assigns = assign(assigns, left: left, below: below)

    ~H"""
    <div class="lui-time-series-chart__frame">
      <div
        :if={@axes}
        class="lui-time-series-chart__labels lui-time-series-chart__y"
        aria-hidden="true"
      >
        <span
          :for={{label, at} <- @left}
          class="lui-time-series-chart__y-tick"
          style={"top:#{Plot.percent(at)}"}
        >
          {label}
        </span>
      </div>
      <div
        class="lui-time-series-chart__plot"
        data-part="plot"
        data-stacked-from={@plot.stacked_from}
        role="slider"
        tabindex="0"
        aria-label={@label}
        aria-orientation={@plot.horizontal? && "vertical"}
        aria-valuemin="1"
        aria-valuemax={length(@plot.at)}
        aria-valuenow="1"
        aria-valuetext={first_value(@plot)}
        style={
          @plot.band &&
            "--lui-chart-band:#{Plot.percent(@plot.band)};--lui-chart-bars:#{@plot.side_by_side}"
        }
      >
        <svg class="lui-time-series-chart__svg" aria-hidden="true">
          <g :if={@grid} class="lui-time-series-chart__grid">
            <.rule :for={at <- @plot.grid} at={at} across={!@plot.horizontal?} />
          </g>
          <g :if={@plot.zero} class="lui-time-series-chart__zero">
            <.rule at={@plot.zero} across={!@plot.horizontal?} />
          </g>
          <.marks
            :for={{group, i} <- drawing_order(@plot)}
            group={group}
            fill_id={@hero && "#{@id}-fill-#{i}"}
          />
          <g :for={{_, _, at} <- @plot.references} class="lui-time-series-chart__reference">
            <.rule at={at} across={!@plot.horizontal?} />
          </g>
          <g :for={{_, _, at} <- @plot.annotations} class="lui-time-series-chart__annotation">
            <.rule at={at} across={@plot.horizontal?} />
          </g>
        </svg>
        <span
          :for={{label, value, at} <- @plot.references}
          class="lui-time-series-chart__note"
          style={if @plot.horizontal?, do: beside(at), else: above(at)}
        >
          {label}: {value}
        </span>
        <span
          :for={{label, _, at} <- @plot.annotations}
          class="lui-time-series-chart__note"
          style={if @plot.horizontal?, do: above(at), else: beside(at)}
        >
          {label}
        </span>
        <div
          class="lui-time-series-chart__overlay"
          data-part="overlay"
          aria-hidden="true"
          hidden
        >
          <i
            :for={group <- if(@plot.band, do: [], else: @plot.groups)}
            data-part="dot"
            style={color(group)}
          ></i>
          <div class="lui-time-series-chart__tooltip" data-part="tooltip">
            <div class="lui-time-series-chart__tooltip-date" data-part="label"></div>
            <div
              :for={group <- @plot.groups}
              class="lui-time-series-chart__tooltip-row"
              data-part="row"
              data-key={group.key}
            >
              <span class="lui-time-series-chart__tooltip-label">
                <i style={color(group)}></i>{group.label}
              </span>
              <strong data-part="value"></strong>
            </div>
            <div :if={@plot.total?} class="lui-time-series-chart__tooltip-row" data-part="total">
              <span class="lui-time-series-chart__tooltip-label">Total</span>
              <strong data-part="value"></strong>
            </div>
          </div>
        </div>
      </div>
      <div
        :if={@axes}
        class="lui-time-series-chart__labels lui-time-series-chart__x"
        style={"--lui-chart-ticks:#{length(@below)};--lui-chart-room:#{Plot.room(@plot, @below)}ch"}
        aria-hidden="true"
      >
        <span
          :for={{label, at} <- @below}
          class="lui-time-series-chart__x-tick"
          style={"left:#{Plot.percent(at)}"}
        >
          {label}
        </span>
      </div>
    </div>
    """
  end

  defp first_value(%{rows: [%{label: x, values: values} | _], groups: groups, total?: total?}) do
    said =
      for {%{ends: [at | _]} = group, value} <- Enum.zip(groups, values),
          at,
          do: "#{group.label}: #{value}"

    total = if total?, do: ["Total: #{List.last(values)}"], else: []
    "#{x}. #{Enum.join(said ++ total, ", ")}"
  end

  # The layers of an area all reach down to zero, so the first one covers the others.
  defp drawing_order(%{groups: groups, stacked_from: from, band: band}) do
    {primary, comparison} =
      groups |> Enum.with_index() |> Enum.split_with(&(not elem(&1, 0).comparison?))

    if(from && !band, do: Enum.reverse(primary), else: primary) ++ comparison
  end

  # Text next to a vertical line, on the side that has room for it.
  defp beside(at) when at > 5000, do: "top:0;right:#{Plot.percent(10_000 - at)}"
  defp beside(at), do: "top:0;left:#{Plot.percent(at)}"

  # Text on a horizontal line, and still inside the plot when that is the top one.
  defp above(at), do: "right:0;bottom:min(#{Plot.percent(10_000 - at)},100% - 1.5em)"

  defp color(%{color: color}), do: "--lui-series-color:#{color}"

  defp rule(assigns) do
    ~H"""
    <line :if={@across} x2="100%" y1={Plot.percent(@at)} y2={Plot.percent(@at)} />
    <line :if={!@across} y2="100%" x1={Plot.percent(@at)} x2={Plot.percent(@at)} />
    """
  end

  # One series. Paths stretch with the box they are in, and their stroke does not. A dot or a
  # rounded bar would stretch as well, so those have their place in percent instead. The CSS places
  # the thickness of a bar around `--at`: a share of the plot, up to a limit in rem.
  defp marks(assigns) do
    ~H"""
    <g
      class={
        if @group.comparison?,
          do: "lui-time-series-chart__comparison",
          else: "lui-time-series-chart__series"
      }
      data-key={@group.key}
      style={"#{color(@group)}#{@group.bar && ";--lui-chart-bar:#{@group.bar}"}"}
    >
      <linearGradient :if={@fill_id} id={@fill_id} x2="0" y2="1">
        <stop
          :for={{offset, opacity} <- [{0, 0.34}, {1, 0}]}
          offset={offset}
          stop-color="var(--lui-series-color)"
          stop-opacity={opacity}
        />
      </linearGradient>
      <.run
        :for={run <- @group.runs}
        run={run}
        class="lui-time-series-chart__line"
        style={@fill_id && "fill:url(##{@fill_id});fill-opacity:1"}
      />
      <svg :if={@group.paths != []} viewBox="0 0 10000 10000" preserveAspectRatio="none">
        <path
          :for={path <- @group.paths}
          class={
            if @group.comparison?,
              do: "lui-time-series-chart__line",
              else: "lui-time-series-chart__area"
          }
          d={path}
        />
      </svg>
      <rect
        :for={{at, box} <- @group.bars}
        class="lui-time-series-chart__bar"
        style={"--at:#{at}"}
        rx="2"
        {box}
      />
      <circle
        :for={{x, y} <- @group.dots}
        class="lui-time-series-chart__point"
        cx={Plot.percent(x)}
        cy={Plot.percent(y)}
        r="3"
      />
    </g>
    """
  end

  # An unbroken line in a box of its own, which cuts off the sides that `Plot` adds to it.
  defp run(assigns) do
    ~H"""
    <svg
      x={Plot.percent(@run.x)}
      y="-5%"
      width={Plot.percent(@run.width)}
      height="110%"
      viewBox={"#{@run.x} -500 #{@run.width} 11000"}
      preserveAspectRatio="none"
    >
      <path class={assigns[:class]} d={@run.d} style={assigns[:style]} />
    </svg>
    """
  end

  # The hook reads the places, the labels and the values from here. Each row has its own, so a new
  # value sends one row.
  defp table(assigns) do
    ~H"""
    <table data-part="values">
      <caption>{@label}</caption>
      <thead>
        <tr>
          <th scope="col">{if @chart.kind == :time, do: "Date", else: "Category"}</th>
          <th :for={group <- @chart.groups} scope="col">{group.label}</th>
          <th :if={@chart.total?} scope="col">Total</th>
        </tr>
      </thead>
      <tbody>
        <tr :for={row <- @chart.rows} data-at={row.at} data-event={row.event}>
          <th scope="row">{row.label}</th>
          <td :for={value <- row.values}>{value}</td>
        </tr>
      </tbody>
      <tfoot :if={@chart.references != [] or @chart.annotations != []}>
        <tr :for={{label, value, _} <- @chart.references ++ @chart.annotations}>
          <th scope="row">{label}</th>
          <td colspan={length(hd(@chart.rows).values)}>{value}</td>
        </tr>
      </tfoot>
    </table>
    """
  end

  @doc """
  The shape of a trend, without axes. It fills the width it gets, and is a neighbour of a number
  rather than a chart to read.

      <.sparkline series={[8, 12, 9, 15, 14, 21]} aria_label="Load is rising" />

  It is drawn in the color of `--lantern-chart-1`. Give it a `color` in `style` for another one:

      <.sparkline series={@errors} style="color: var(--lantern-danger)" />

  For counts per day, `variant="bar"` starts at zero and leaves no doubt about an empty day:

      <.sparkline variant="bar" height={24} series={[3, 0, 5, 2, 8]} aria_label="Orders per day" />
  """
  attr(:variant, :string,
    default: "line",
    values: ~w(line bar),
    doc: "A line, or a bar for each."
  )

  attr(:series, :list,
    default: [],
    doc: "The numbers, from left to right. A nil keeps its place and breaks the line."
  )

  attr(:height, :integer, default: 40, doc: "Height in pixels.")

  attr(:aria_label, :string,
    default: nil,
    doc: "What the trend shows. Without it screen readers skip the picture."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(color),
    doc: "HTML and `phx-*` attributes for the `svg`."
  )

  def sparkline(assigns) do
    {color, rest} = Map.pop(assigns.rest, :color)
    Deprecated.warn_attrs(:sparkline, %{color: color}, color: ~s|style="color: ..."|)

    rest = if color, do: Map.put_new(rest, :style, "color:#{color}"), else: rest
    series = assigns.series || []
    bars = assigns.variant == "bar" && Plot.sparkbars(series)

    assigns =
      assign(assigns, bars: bars, line: !bars && Plot.sparkline(series), rest: rest)

    ~H"""
    <svg
      :if={@bars || @line}
      class={Class.merge(["lui-sparkline", @class])}
      height={@height || 40}
      role={@aria_label && "img"}
      aria-label={@aria_label}
      aria-hidden={!@aria_label && "true"}
      {@rest}
    >
      <%!-- A zero still shows as a thin line. --%>
      <rect
        :for={{x, y, width, height} <- @bars || []}
        x={Plot.percent(x)}
        y={Plot.percent(y)}
        width={Plot.percent(width)}
        height={if height == 0, do: "1", else: Plot.percent(height)}
        rx="1"
      />
      <.run :for={run <- (@line && @line.runs) || []} run={run} />
      <circle
        :for={{x, y} <- (@line && @line.dots) || []}
        cx={Plot.percent(x)}
        cy={Plot.percent(y)}
        r="2.5"
      />
    </svg>
    """
  end

  @doc """
  A card with a title and a number in front of a chart.

      <.chart_card title="Sign-ups" value="1,204">
        <:actions>
          <.button size="sm" phx-click="range" phx-value-days="7">7 days</.button>
        </:actions>
        <.time_series_chart type="area" series={@signups} aria_label="Sign-ups per day" />
        <:footer_note>Without test accounts.</:footer_note>
      </.chart_card>

  The title is an `h2`. Under a heading of your own, bring the level that follows it:

      <.chart_card>
        <:heading><h3>Sign-ups</h3></:heading>
        <.time_series_chart type="area" series={@signups} aria_label="Sign-ups per day" />
      </.chart_card>
  """
  attr(:id, :string, default: nil, doc: "Generated when left out.")
  attr(:title, :string, default: nil, doc: "What the chart is about. It names the card.")
  attr(:value, :any, default: nil, doc: "The number people look for, already formatted.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the card.")
  slot(:heading, doc: "Replaces the `title`, for a heading of another level.")
  slot(:actions, doc: "Controls at the top right, such as the period.")
  slot(:range_controls, doc: "Deprecated, use `actions`.")
  slot(:inner_block, required: true, doc: "The chart.")
  slot(:footer_note, doc: "A remark under the chart.")

  def chart_card(assigns) do
    if assigns.range_controls != [],
      do: Deprecated.warn_attrs(:chart_card, assigns, range_controls: "the actions slot")

    assigns = Shared.put_id(assigns, assigns.id, "chart-card")

    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-card lui-chart-card", @class])}
      aria-labelledby={"#{@id}-title"}
      {@rest}
    >
      <header class="lui-chart-card__header">
        <div class="lui-chart-card__heading">
          <div id={"#{@id}-title"} class="lui-chart-card__title">
            <h2 :if={@title && @heading == []}>{@title}</h2>
            {render_slot(@heading)}
          </div>
          <div :if={@value != nil} class="lui-chart-card__value">{@value}</div>
        </div>
        <div :if={@actions != [] || @range_controls != []} class="lui-chart-card__actions">
          {render_slot(@actions)}{render_slot(@range_controls)}
        </div>
      </header>
      <div class="lui-chart-card__content">{render_slot(@inner_block)}</div>
      <footer :if={@footer_note != []} class="lui-chart-card__footer">
        {render_slot(@footer_note)}
      </footer>
    </section>
    """
  end

  # ── Deprecated ──────────────────────────────────────────────────────────────────────────────

  @doc """
  Deprecated: `time_series_chart/1` with `type="area"` draws the same.

      <.area_chart id="prices" series={[%{date: "2026-12-01", value: 24.5}, %{date: "2026-12-02", value: 27.1}]} />
  """
  attr(:id, :string, default: nil, doc: "Generated when left out.")
  attr(:series, :list, default: [], doc: "`%{date, value}` for each point.")
  attr(:height, :integer, default: 250, doc: "Height of the plot in pixels.")
  attr(:value_format, :any, default: :number, doc: "As in `time_series_chart/1`.")
  attr(:smooth, :boolean, default: true, doc: "Curve the line between the points.")

  attr(:gap_after_days, :integer,
    default: nil,
    doc: "Break the line where more days are missing."
  )

  attr(:zero_baseline, :boolean, default: true, doc: "Start the axis at zero.")

  attr(:empty, :string,
    default: nil,
    doc: "Shown when there are no points. Without it: `No data`."
  )

  attr(:aria_label, :string, default: nil, doc: "What the chart shows. Without it: `Chart`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the outer element.")

  @deprecated "Use time_series_chart/1 with type=\"area\". Removed in 1.0."
  def area_chart(assigns) do
    Deprecated.warn(:area_chart, ~s|<.time_series_chart type="area">|)

    points = for %{y: y} = point <- old_points(assigns.series, [:date]), y, do: point
    assigns = assign(assigns, :points, break_gaps(points, assigns.gap_after_days))

    ~H"""
    <.time_series_chart
      id={@id}
      type="area"
      series={[%{label: "Value", points: @points}]}
      curve={if @smooth, do: "monotone", else: "linear"}
      baseline={if @zero_baseline, do: "zero", else: "auto"}
      height={@height}
      value_format={@value_format}
      empty={@empty}
      aria_label={@aria_label}
      class={@class}
      {@rest}
    />
    """
  end

  @doc """
  Deprecated: `time_series_chart/1` draws the same.

      <.line_chart id="cpu" series={[%{label: "web-1", points: [{~U[2026-12-01 14:00:00Z], 0.25}]}]} />
  """
  attr(:id, :string, default: nil, doc: "Generated when left out.")

  attr(:series, :list,
    default: [],
    doc: "`%{label, points}` for each series. A point is `{time, value}` or `%{time, value}`."
  )

  attr(:height, :integer, default: 200, doc: "Height of the plot in pixels.")
  attr(:value_format, :any, default: :number, doc: "As in `time_series_chart/1`.")

  attr(:empty, :string,
    default: nil,
    doc: "Shown when there are no points. Without it: `No data`."
  )

  attr(:aria_label, :string, default: nil, doc: "What the chart shows. Without it: `Chart`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(legend),
    doc: "HTML and `phx-*` attributes for the outer element."
  )

  @deprecated "Use time_series_chart/1. Removed in 1.0."
  def line_chart(assigns) do
    Deprecated.warn(:line_chart, "<.time_series_chart>")
    {legend, rest} = Map.pop(assigns.rest, :legend)

    Deprecated.warn_attrs(:line_chart, %{legend: legend != nil},
      legend: "<.time_series_chart>, which has a legend when it has two series,"
    )

    lines =
      for line <- assigns.series || [] do
        %{
          label: line[:label] || line["label"],
          color: line[:color] || line["color"],
          points: old_points(line[:points] || line["points"], [:time, :date])
        }
      end

    assigns = assign(assigns, lines: lines, rest: rest)

    ~H"""
    <.time_series_chart
      id={@id}
      series={@lines}
      curve="monotone"
      height={@height}
      value_format={@value_format}
      empty={@empty}
      aria_label={@aria_label}
      class={@class}
      {@rest}
    />
    """
  end

  defp break_gaps(points, nil), do: points

  # A point without a value breaks the line.
  defp break_gaps(points, days) do
    dates = points |> Enum.map(&to_date(&1.x)) |> Enum.sort(Date)

    gaps =
      for {from, to} <- Enum.zip(dates, Enum.drop(dates, 1)),
          Date.diff(to, from) > days,
          do: %{x: Date.add(from, 1), y: nil}

    points ++ gaps
  end

  defp to_date(%Date{} = date), do: date
  defp to_date(text), do: Date.from_iso8601!(text)

  # 0.12 left out what it could not draw.
  defp old_points(points, names) do
    for point <- points || [],
        {x, y} = old_point(point, names),
        x,
        is_nil(y) or is_number(y),
        do: %{x: x, y: y}
  end

  defp old_point({x, y}, _names), do: {x, y}

  defp old_point(point, names),
    do: {Enum.find_value(names, &(point[&1] || point["#{&1}"])), point[:value] || point["value"]}
end
