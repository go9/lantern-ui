defmodule LanternUI.Agent.InsightCards do
  @moduledoc """
  `insight_cards/1` shows what an agent found, one finding at a time: a sentence, a small chart
  and a question to go on with. `insight_chart/1` and `insight_split/1` are the charts.
  """
  use Phoenix.Component

  import LanternUI.Components.Button
  import LanternUI.Components.Icon

  alias LanternUI.Charts.Geometry
  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  Each `:card` is a finding. The arrows turn the pages in the browser:

      <.insight_cards id="insights">
        <:card ask="Should I rebalance flavors?" on_ask="rebalance">
          <p>Rocky Road is down <.pill color="danger">-6%</.pill>.</p>
          <.insight_chart label="Rocky Road">
            <:series name="Rocky Road" values={[-2.9, -3.4, -3.1, -4.4]} color="warning" />
          </.insight_chart>
        </:card>
      </.insight_cards>

  Give a card an `id` when new ones can come in front of it. Then the person stays on the one
  they are reading.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:title, :string, default: nil, doc: "The heading. `Insights` without it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :card, required: true, doc: "One finding: a paragraph and a chart." do
    attr(:id, :string, doc: "Element id, to stay on it when cards come and go.")
    attr(:ask, :string, doc: "A question the person can send with one click.")
    attr(:on_ask, :any, doc: "Event or `JS` command for that click.")
  end

  def insight_cards(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "insights")

    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-agent-insights", @class])}
      aria-label={@title || Shared.translate("Insights")}
      phx-hook="LanternAgentInsights"
      {@rest}
    >
      <header>
        <strong>{@title || Shared.translate("Insights")}</strong>
        <span aria-hidden="true">{length(@card)}</span>
        <span
          class="lui-sr-only"
          role="status"
          data-page
          data-text={Shared.translate("%{page} of %{total}")}
          phx-update="ignore"
          id={"#{@id}-page"}
        ></span>
        <div :if={length(@card) > 1}>
          <.button
            type="button"
            size="icon-xs"
            variant="ghost"
            aria-label={Shared.translate("Previous insight")}
            data-step="-1"
          ><.icon name="chevron-left" /></.button>
          <.button
            type="button"
            size="icon-xs"
            variant="ghost"
            aria-label={Shared.translate("Next insight")}
            data-step="1"
          ><.icon name="chevron-right" /></.button>
        </div>
      </header>
      <div>
        <article
          :for={{card, i} <- Enum.with_index(@card)}
          id={card[:id] || "#{@id}-card-#{i}"}
          data-current={i == 0}
        >
          {render_slot(card)}
          <.button
            :if={card[:ask]}
            type="button"
            size="sm"
            variant="outline"
            class="lui-agent-btn"
            phx-click={card[:on_ask]}
          >{card.ask}</.button>
        </article>
      </div>
    </section>
    """
  end

  @doc """
  Lines to run a finger or a pointer along. All series have the same number of values, with
  `nil` where one is missing. With more than one, each has a button that hides its line:

      <.insight_chart label="Return this month" format={&"\#{&1}%"}>
        <:series name="Mint" values={[-2.9, -3.4, -4.4]} color="warning" value="-4.4%" tone="danger">
          -$2,377
        </:series>
        <:series name="Lemon" values={[0.2, 0.6, 1.1]} color="accent" value="+1.1%" tone="success">
          +$617
        </:series>
      </.insight_chart>

  A `value` puts the series above the chart in large type. With `labels` the chart has lines
  and names along the bottom:

      <.insight_chart label="Freezer cost" labels={~w(Jan Feb Mar)} format={&"$\#{&1}"}>
        <:title>High freezer cost</:title>
        <:series name="Cost" values={[274, 331, 2112]} color="danger" />
        <b>$2,112</b> <small>against $277</small>
      </.insight_chart>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:label, :string, required: true, doc: "What the lines show. It is above them.")
  attr(:labels, :list, default: nil, doc: "A name for each point, for instance the month.")

  attr(:format, :any,
    default: nil,
    doc: "Function that turns a value into text. `to_string/1` without it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :series, required: true, doc: "One line. Its content goes below its `value`." do
    attr(:name, :string, required: true)
    attr(:values, :list, required: true, doc: "Numbers, from old to new. `nil` for a gap.")

    attr(:color, :any,
      doc: "A color of Lantern, `cyan`, or 1 to 6 from its charts. `accent` without it."
    )

    attr(:value, :string, doc: "What to show above the chart in large type.")
    attr(:tone, :string, doc: "`success` or `danger`: the color of that value.")
  end

  slot(:title, doc: "A line above the chart.")
  slot(:actions, doc: "Opposite the `label`, for instance `tabs_list/1` to change the metric.")
  slot(:inner_block, doc: "What is below the chart. `b` is large and `small` is grey.")

  def insight_chart(assigns) do
    format = assigns.format || (&to_string/1)

    {low, high} =
      assigns.series
      |> Enum.flat_map(& &1.values)
      |> Enum.reject(&is_nil/1)
      |> Enum.min_max(fn -> {0, 0} end)

    count = assigns.series |> Enum.map(&length(&1.values)) |> Enum.min()

    series =
      for series <- assigns.series do
        points =
          for {value, i} <- Enum.with_index(series.values),
              value != nil,
              do: {Geometry.scale(i, 0, count - 1), y(value, low, high)}

        {end_x, end_y} = List.last(points, {0, 0})

        Map.merge(series, %{
          color: series[:color] || "accent",
          path: path(points),
          end: end_y,
          rest: 1 - end_x / 10_000,
          texts: Enum.map(series.values, &(&1 && format.(&1)))
        })
      end

    last = max(count - 1, 0)

    # The hook says the same for the other points.
    spoken =
      for {name, text} <- [
            {nil, Enum.at(assigns.labels || [], last)}
            | Enum.map(series, &{&1.name, Enum.at(&1.texts, last)})
          ],
          text != nil,
          do: String.trim("#{name} #{text}")

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "insight-chart")
      |> assign(:series, series)
      |> assign(:last, last)
      |> assign(:spoken, Enum.join(spoken, ", "))
      |> assign(:values?, Enum.any?(series, & &1[:value]))

    ~H"""
    <div id={@id} class={Class.merge(["lui-agent-insight", @class])} {@rest}>
      <div :if={@title != []} class="lui-agent-insight-title">{render_slot(@title)}</div>
      <div :if={@values?} class="lui-agent-insight-values">
        <div :for={series <- @series} data-color={series.color}>
          <span><i></i>{series.name}</span>
          <b data-tone={series[:tone]}>{series[:value]}</b>
          <span :if={series.inner_block} data-tone={series[:tone]}>{render_slot(series)}</span>
        </div>
      </div>
      <div
        id={"#{@id}-plot"}
        class="lui-agent-insight-box"
        data-names={Jason.encode!(Enum.map(@series, & &1.name))}
        data-texts={Jason.encode!(Enum.map(@series, & &1.texts))}
        data-labels={Jason.encode!(@labels)}
        phx-hook="LanternAgentScrub"
      >
        <div class="lui-agent-insight-bar">
          <span>{@label}</span>{render_slot(@actions)}
        </div>
        <div
          :if={match?([_, _ | _], @series)}
          class="lui-agent-insight-lines"
          role="group"
          aria-label={Shared.translate("Lines of %{label}", label: @label)}
        >
          <button
            :for={{series, i} <- Enum.with_index(@series)}
            type="button"
            aria-pressed="true"
            data-series={i}
            data-color={series.color}
          ><i></i><span class={@values? && "lui-sr-only"}>{series.name}</span></button>
        </div>
        <div
          class="lui-agent-insight-plot"
          role="slider"
          tabindex="0"
          aria-label={@label}
          aria-valuemin="0"
          aria-valuemax={@last}
          aria-valuenow={@last}
          aria-valuetext={@spoken}
        >
          <svg viewBox="0 0 10000 10000" preserveAspectRatio="none" aria-hidden="true">
            <g :if={@labels}>
              <line :for={y <- [2700, 5750, 8800]} x2="10000" y1={y} y2={y} />
            </g>
            <g
              :for={{series, i} <- Enum.with_index(@series)}
              data-series={i}
              data-color={series.color}
            >
              <line x2="10000" y1={series.end} y2={series.end} />
              <path d={series.path} />
            </g>
          </svg>
          <i
            :for={{series, i} <- Enum.with_index(@series)}
            data-series={i}
            data-color={series.color}
            style={"top: #{series.end / 100}%; --rest: #{series.rest}"}
          ></i>
          <div :if={@labels} class="lui-agent-insight-axis" aria-hidden="true">
            <span :for={label <- @labels}>{label}</span>
          </div>
          <span class="lui-agent-insight-cursor" hidden></span>
          <span class="lui-agent-insight-tip" hidden aria-hidden="true">
            <span
              :for={{series, i} <- Enum.with_index(@series)}
              data-series={i}
              data-color={series.color}
            ><i></i><b></b></span>
          </span>
        </div>
      </div>
      <div :if={@inner_block != []} class="lui-agent-insight-foot">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  # From the top down, with room for the tooltip and the names.
  defp y(value, low, high), do: 8600 - round(Geometry.scale(value, low, high) * 0.62)

  defp path([]), do: nil

  defp path([first | _] = points),
    do: [?M, Geometry.pair(first), Geometry.curve(points, "monotone")]

  @doc """
  How a total is divided. A click on a part shows its amount and its text:

      <.insight_split label="Vanilla allocation">
        <:part name="Vanilla" percent={72.5} amount="$51,785" color="warning">
          Most of your stock is in one flavor.
        </:part>
        <:part name="Mint" percent={27.5} amount="$19,642" color="success">Two weeks left.</:part>
      </.insight_split>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:label, :string, required: true, doc: "What is divided.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:title, doc: "Replaces the `label` as the line above.")

  slot :part, required: true, doc: "One part. Its content shows while it is chosen." do
    attr(:name, :string, required: true)
    attr(:percent, :any, required: true, doc: "Its share, as a number.")
    attr(:amount, :string, doc: "What that is, in large type while it is chosen.")
    attr(:color, :any, doc: "A color of Lantern, `cyan`, or 1 to 6 from its charts.")
  end

  def insight_split(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "insight-split")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-insight lui-agent-split", @class])}
      phx-hook="LanternAgentSplit"
      {@rest}
    >
      <div class="lui-agent-insight-title">{render_slot(@title) || @label}</div>
      <div :if={Enum.any?(@part, & &1[:amount])} class="lui-agent-split-amount">
        <b :for={{part, i} <- Enum.with_index(@part)} data-part={i} data-on={i == 0}>{part[:amount]}</b>
      </div>
      <div class="lui-agent-split-bar" aria-hidden="true">
        <label
          :for={{part, i} <- Enum.with_index(@part)}
          for={"#{@id}-#{i}"}
          style={"flex-grow: #{part.percent}"}
          data-color={part[:color]}
          data-part={i}
          data-on={i == 0}
        ></label>
      </div>
      <div class="lui-agent-split-parts" role="group" aria-label={@label}>
        <button
          :for={{part, i} <- Enum.with_index(@part)}
          id={"#{@id}-#{i}"}
          type="button"
          aria-pressed={to_string(i == 0)}
          data-color={part[:color]}
          data-part={i}
          data-name={part.name}
        ><i></i>{part.name} {part.percent}%</button>
      </div>
      <div class="lui-agent-split-text" role="status">
        <div
          :for={{part, i} <- Enum.with_index(@part)}
          data-color={part[:color]}
          data-part={i}
          data-on={i == 0}
        >
          <strong>{part.name}</strong>{if part.inner_block, do: render_slot(part)}
        </div>
      </div>
    </div>
    """
  end
end
