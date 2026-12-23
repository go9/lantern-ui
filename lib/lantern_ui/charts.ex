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
  `on_select`, a click or Enter sends them to the LiveView, so that it can show more about them:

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
    values: ~w(zero auto),
    doc: "`auto` fits the axis to the values, for prices that change little. Keep bars at `zero`."
  )

  attr(:orientation, :string,
    default: "vertical",
    values: ~w(vertical horizontal),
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

  attr(:glyphs, :boolean, default: false, doc: "Put a dot on every point of a line.")
  attr(:grid, :boolean, default: true, doc: "Show the grid lines.")
  attr(:axes, :boolean, default: true, doc: "Show the labels of both axes.")

  attr(:variant, :string,
    default: "default",
    values: ~w(default hero),
    doc: "`hero` is for the one chart at the top of a page: edge to edge, without axes."
  )

  attr(:data_table, :string,
    default: "hidden",
    values: ~w(hidden disclosure),
    doc: "The values as a table: for screen readers only, or also under a button for everyone."
  )

  attr(:empty_message, :string, default: "No data", doc: "Shown when there is nothing to draw.")
  attr(:aria_label, :string, default: "Chart", doc: "What the chart shows, for screen readers.")

  attr(:on_select, :string, default: nil, doc: "Event for a click, a tap or Enter on an `x`.")
  attr(:on_hover, :string, default: nil, doc: "Event when a reader rests on an `x`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(select_event hover_event),
    doc: "HTML and `phx-*` attributes for the outer element."
  )

  def time_series_chart(assigns) do
    assigns = assigns |> Shared.put_id(assigns.id, "chart") |> plain() |> events()
    data = Plot.data(assigns.series, assigns.visible_series, assigns.comparison)
    empty? = Plot.empty?(data)
    layout = if assigns.type == "area", do: "line", else: assigns.type
    series = [:series, :visible_series, :comparison]

    # LiveView sends a part of the template again when an assign in it changed. These say which
    # attributes each part comes from, so that a new `type` does not send all the values again.
    assigns =
      assigns
      |> derive([:type], layout: layout)
      |> derive(series, data: data, empty?: empty?)
      |> derive([:value_format | series], rows: Plot.rows(data, assigns.value_format))
      |> derive(
        [:value_format, :curve, :baseline, :orientation, :variant, :glyphs] ++
          [:reference_lines, :annotations | series],
        plot: if(!empty?, do: Plot.plot(data, layout, options(assigns)))
      )

    ~H"""
    <div
      id={@id}
      class={
        Class.merge([
          "lui-time-series-chart",
          @variant == "hero" && "lui-time-series-chart--hero",
          @class
        ])
      }
      data-type={@type}
      data-on-select={@on_select}
      data-on-hover={@on_hover}
      data-points={if @on_select || @on_hover, do: Plot.events(@data)}
      style={"--lui-chart-height:#{@height}px"}
      phx-hook="ChartInteraction"
      {@rest}
    >
      <div :if={@empty?} class="lui-time-series-chart__empty">{@empty_message}</div>
      <%!-- The key makes another layout a new element: all of it is sent, and only then. --%>
      <.plot
        :for={layout <- if(@empty?, do: [], else: [@layout])}
        :key={layout}
        id={@id}
        plot={@plot}
        rows={@rows}
        label={@aria_label}
        hero={@variant == "hero"}
        grid={@grid && @variant != "hero"}
        axes={@axes && @variant != "hero"}
      />
      <.legend :if={@variant != "hero" && !@empty? && length(@data.series) > 1} data={@data} />
      <details :if={@data_table == "disclosure" && !@empty?} class="lui-time-series-chart__table">
        <summary>Show the values</summary>
        <.table data={@data} rows={@rows} label={@aria_label} references={@plot.references} />
      </details>
      <%!-- A table ignores a 1px size and keeps its full height, so a box around it hides it. --%>
      <div :if={@data_table != "disclosure" && !@empty?} class="lui-sr-only">
        <.table data={@data} rows={@rows} label={@aria_label} references={@plot.references} />
      </div>
    </div>
    """
  end

  # What a caller left out as nil, and the atoms that 0.12 took instead of strings.
  defp plain(assigns) do
    one_of = fn value, [default | _] = values ->
      value = to_string(value)
      if value in values, do: value, else: default
    end

    type = if to_string(assigns.type) == "grouped_bar", do: "bar", else: assigns.type

    Map.merge(assigns, %{
      type: one_of.(type, @types),
      curve: one_of.(assigns.curve, @curves),
      baseline: one_of.(assigns.baseline, ~w(zero auto)),
      orientation: one_of.(assigns.orientation, ~w(vertical horizontal)),
      variant: one_of.(assigns.variant, ~w(default hero)),
      data_table: one_of.(assigns.data_table, ~w(hidden disclosure)),
      height: assigns.height || 240,
      aria_label: assigns.aria_label || "Chart",
      series: assigns.series || [],
      comparison: assigns.comparison || [],
      reference_lines: assigns.reference_lines || [],
      annotations: assigns.annotations || []
    })
  end

  # The names of 0.12: `select_event` and `hover_event`.
  defp events(assigns) do
    {old, rest} = Map.split(assigns.rest, [:select_event, :hover_event])

    for {name, _} <- old do
      new = if name == :select_event, do: "on_select", else: "on_hover"
      Deprecated.warn(name, "#{new} on <.time_series_chart>")
    end

    Map.merge(assigns, %{
      rest: rest,
      on_select: assigns.on_select || old[:select_event],
      on_hover: assigns.on_hover || old[:hover_event]
    })
  end

  defp derive(assigns, sources, values) do
    if Enum.any?(sources, &changed?(assigns, &1)),
      do: assign(assigns, values),
      else: Map.merge(assigns, Map.new(values))
  end

  defp options(assigns) do
    %{
      value_format: assigns.value_format,
      curve: assigns.curve,
      fit?: assigns.baseline == "auto",
      horizontal?: assigns.orientation == "horizontal",
      hero?: assigns.variant == "hero",
      glyphs?: assigns.glyphs,
      reference_lines: assigns.reference_lines,
      annotations: assigns.annotations
    }
  end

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
        data-at={Enum.join(@plot.at, ",")}
        role="slider"
        tabindex="0"
        aria-label={@label}
        aria-orientation={@plot.horizontal? && "vertical"}
        aria-valuemin="1"
        aria-valuemax={length(@plot.at)}
        aria-valuenow="1"
        aria-valuetext={first_value(@rows, @plot.groups)}
      >
        <svg class="lui-time-series-chart__svg" aria-hidden="true">
          <g :if={@grid} class="lui-time-series-chart__grid">
            <.rule :for={at <- @plot.grid} at={at} across={!@plot.horizontal?} />
          </g>
          <g :if={@plot.zero} class="lui-time-series-chart__zero">
            <.rule at={@plot.zero} across={!@plot.horizontal?} />
          </g>
          <.marks
            :for={{group, i} <- Enum.with_index(@plot.groups)}
            group={group}
            fill_id={@hero && "#{@id}-fill-#{i}"}
          />
          <g :for={{_, _, at} <- @plot.references} class="lui-time-series-chart__reference">
            <.rule at={at} across={!@plot.horizontal?} />
          </g>
          <g :for={{_, at} <- @plot.annotations} class="lui-time-series-chart__annotation">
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
          :for={{label, at} <- @plot.annotations}
          class="lui-time-series-chart__note"
          style={if @plot.horizontal?, do: above(at), else: beside(at)}
        >
          {label}
        </span>
        <div
          class="lui-time-series-chart__overlay"
          data-part="overlay"
          style={@plot.band && "--lui-chart-band:#{Plot.percent(@plot.band)}"}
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
              data-ends={Enum.join(group.ends, ",")}
            >
              <span class="lui-time-series-chart__tooltip-label">
                <i style={color(group)}></i>{group.label}
              </span>
              <strong data-part="value"></strong>
            </div>
          </div>
        </div>
      </div>
      <div
        :if={@axes}
        class="lui-time-series-chart__labels lui-time-series-chart__x"
        style={"--lui-chart-ticks:#{length(@below)}"}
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

  defp first_value([{x, values} | _], groups) do
    said =
      for {%{ends: [at | _]} = group, value} <- Enum.zip(groups, values),
          at,
          do: "#{group.label}: #{value}"

    "#{x}. #{Enum.join(said, ", ")}"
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
  # rounded bar would stretch as well, so those have their place in percent instead.
  defp marks(assigns) do
    ~H"""
    <g
      class={
        if @group.comparison?,
          do: "lui-time-series-chart__comparison",
          else: "lui-time-series-chart__series"
      }
      style={color(@group)}
    >
      <linearGradient :if={@fill_id} id={@fill_id} x2="0" y2="1">
        <stop offset="0" stop-opacity="0.34" /><stop offset="1" stop-opacity="0" />
      </linearGradient>
      <svg
        :for={run <- @group.runs}
        x={Plot.percent(run.x)}
        y="-5%"
        width={Plot.percent(run.width)}
        height="110%"
        viewBox={"#{run.x} -500 #{run.width} 11000"}
        preserveAspectRatio="none"
      >
        <path
          class="lui-time-series-chart__line"
          d={run.d}
          style={@fill_id && "--lui-chart-fill:url(##{@fill_id})"}
        />
      </svg>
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
        :for={{x, y, width, height} <- @group.bars}
        class="lui-time-series-chart__bar"
        x={x}
        y={y}
        width={width}
        height={height}
        rx="2"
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

  defp legend(assigns) do
    ~H"""
    <div class="lui-time-series-chart__legend">
      <span :for={item <- @data.series} class="lui-time-series-chart__legend-item">
        <i style={color(item)} data-comparison={item.comparison?}></i>{item.label}
      </span>
    </div>
    """
  end

  # The hook reads the labels and the values of the tooltip from here.
  defp table(assigns) do
    ~H"""
    <table data-part="values">
      <caption>{@label}</caption>
      <thead>
        <tr>
          <th scope="col">{if @data.kind == :time, do: "Date", else: "Category"}</th>
          <th :for={item <- @data.series} scope="col">{item.label}</th>
        </tr>
      </thead>
      <tbody>
        <tr :for={{x, values} <- @rows}>
          <th scope="row">{x}</th>
          <td :for={value <- values}>{value}</td>
        </tr>
      </tbody>
      <tfoot :if={@references != []}>
        <tr :for={{label, value, _} <- @references}>
          <th scope="row">{label}</th>
          <td colspan={length(@data.series)}>{value}</td>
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
  """
  attr(:series, :list, default: [], doc: "The numbers, from left to right.")
  attr(:height, :integer, default: 40, doc: "Height in pixels.")

  attr(:aria_label, :string,
    default: nil,
    doc: "What the trend shows. Without it screen readers skip the picture."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `svg`.")

  def sparkline(assigns) do
    numbers = Enum.filter(assigns.series || [], &is_number/1)
    assigns = assign(assigns, :line, if(numbers != [], do: Plot.sparkline(numbers)))

    ~H"""
    <svg
      :if={@line}
      class={Class.merge(["lui-sparkline", @class])}
      height={@height || 40}
      role={@aria_label && "img"}
      aria-label={@aria_label}
      aria-hidden={!@aria_label && "true"}
      {@rest}
    >
      <svg viewBox="0 0 10000 10000" preserveAspectRatio="none"><path d={@line.d} /></svg>
      <circle cx="100%" cy={Plot.percent(@line.y)} r="2.5" />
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
  """
  attr(:id, :string, default: nil, doc: "Generated when left out.")
  attr(:title, :string, required: true, doc: "What the chart is about. It names the card.")
  attr(:value, :any, default: nil, doc: "The number people look for, already formatted.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the card.")
  slot(:actions, doc: "Controls at the top right, such as the period.")
  slot(:range_controls, doc: "Deprecated, use `actions`.")
  slot(:inner_block, required: true, doc: "The chart.")
  slot(:footer_note, doc: "A remark under the chart.")

  def chart_card(assigns) do
    if assigns.range_controls != [],
      do: Deprecated.warn(:range_controls, "<:actions> in <.chart_card>")

    assigns = Shared.put_id(assigns, assigns.id, "chart-card")

    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-chart-card", @class])}
      aria-labelledby={"#{@id}-title"}
      {@rest}
    >
      <header class="lui-chart-card__header">
        <div class="lui-chart-card__heading">
          <h2 id={"#{@id}-title"} class="lui-chart-card__title">{@title}</h2>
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
  attr(:empty_message, :string, default: "No data", doc: "Shown when there are no points.")
  attr(:aria_label, :string, default: "Area chart", doc: "What the chart shows.")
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
      empty_message={@empty_message}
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
  attr(:empty_message, :string, default: "No data", doc: "Shown when there are no points.")
  attr(:aria_label, :string, default: "Line chart", doc: "What the chart shows.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the outer element.")

  @deprecated "Use time_series_chart/1. Removed in 1.0."
  def line_chart(assigns) do
    Deprecated.warn(:line_chart, "<.time_series_chart>")

    lines =
      for line <- assigns.series || [] do
        %{
          label: line[:label] || line["label"],
          color: line[:color] || line["color"],
          points: old_points(line[:points] || line["points"], [:time, :date])
        }
      end

    assigns = assign(assigns, :lines, lines)

    ~H"""
    <.time_series_chart
      id={@id}
      series={@lines}
      curve="monotone"
      height={@height}
      value_format={@value_format}
      empty_message={@empty_message}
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

  defp old_points(points, names) do
    for point <- points || [] do
      case point do
        {x, y} ->
          %{x: x, y: y}

        point ->
          %{
            x: Enum.find_value(names, &(point[&1] || point["#{&1}"])),
            y: point[:value] || point["value"]
          }
      end
    end
  end
end
