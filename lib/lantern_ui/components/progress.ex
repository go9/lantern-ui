defmodule LanternUI.Components.Progress do
  @moduledoc """
  `progress/1` shows how much of a task is done, as a bar or a ring. Server render and CSS only.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  # The ring is a circle of radius 14.
  @circumference 2 * :math.pi() * 14

  @doc """
  A bar. Without a `value` it says that work is going on, not how much.

      <.progress value={40} label="Importing contacts" />
      <.progress label="Connecting" />

  With `shape="ring"` it is a circle, for little room. Text inside the tag is shown beside it:

      <.progress shape="ring" value={7} max={19} label="Tests done">7/19</.progress>

  A ring with no `label` and no text is decoration, hidden from screen readers.

  When some of it failed or still waits, name the parts. Each can be a link to what is in it:

      <.progress label="Import">
        <:part label="Imported" value={96} color="success" />
        <:part label="Failed" value={4} color="danger" navigate="/imports/1?only=failed" />
        <:part label="Waiting" value={20} color="neutral" />
      </.progress>

  One bar for several things: a part is as wide as its `value`, filled as far as it is `done`.
  With `legend="none"` the parts themselves are the links or buttons, and hovering one names it:

      <.progress label="Folders" legend="none">
        <:part label="Photos" value={80} done={60} failed={5} on_click="open" />
        <:part label="Notes" value={20} done={20} on_click="open" />
      </.progress>

  With `legend="below"` every part has its word under it, such as the steps of a job.
  The word is quiet until something of it is done. A `hollow` part was passed over, which is not
  done: it is only an outline. `value_text` says in words what the color says:

      <.progress label="Release" legend="below" size="sm">
        <:part label="Build" value={1} color="success" value_text="done" />
        <:part label="No tests" value={1} hollow value_text="skipped" />
        <:part label="Approve" value={1} color="primary" value_text="waits for you" />
        <:part label="Ship" value={1} done={0} value_text="not started" />
      </.progress>

  The same parts with `size="xs"` are a small mark for each, in a line of text or a row of a table.
  Screen readers hear only the `label`, so say there how far it is:

      <.progress label="Step 2 of 3, Test" size="xs">
        <:part label="Build" value={1} color="success" />
        <:part label="Test" value={1} color="info" />
        <:part label="Ship" value={1} done={0} />
      </.progress>
  """
  attr(:shape, :string, default: "bar", values: ~w(bar ring), doc: "A track or a circle.")
  attr(:value, :any, default: nil, doc: "Amount done, a number from 0 to `max`.")

  attr(:max, :any,
    default: nil,
    doc: "Amount that is all of it. 100 when not given, or the sum of the parts."
  )

  attr(:indeterminate, :boolean,
    default: false,
    doc: "Bar only: moving, even with a `value`."
  )

  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg),
    doc:
      "Height of the bar, or width of the ring (28, 40 and 48 px). `xs` is for a bar in a line of text."
  )

  attr(:color, :string,
    default: "accent",
    values: ~w(primary accent success warning danger info neutral),
    doc: "Color of the filled part."
  )

  attr(:shimmer, :boolean,
    default: false,
    doc: "Bar only: a moving sheen while work is going on."
  )

  attr(:label, :string,
    default: nil,
    doc: "Name for screen readers. A bar without one is called \"Progress\"."
  )

  attr(:legend, :string,
    default: "list",
    values: ~w(list below none),
    doc: "Where the parts are named: a list with numbers, a word under each, or only on hover."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :part, doc: "A named part of the bar, with its number in the legend. Replaces `value`." do
    attr(:label, :string, required: true, doc: "What it is.")
    attr(:value, :integer, required: true, doc: "How many.")

    attr(:done, :integer,
      doc: "How many of `value` are done: the part fills as far. Full when left out."
    )

    attr(:failed, :integer, doc: "How many of `value` failed, in red after `done`.")
    attr(:hollow, :boolean, doc: "Only an outline: it was passed over.")
    attr(:value_text, :string, doc: "In words, instead of the numbers, such as `skipped`.")
    attr(:color, :string, doc: "As `color`. The label says the same: color alone is not enough.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Change the URL of this LiveView.")
    attr(:href, :string, doc: "Load a page.")
    attr(:on_click, :any, doc: "Event, sent with the `label`, or a `JS` command.")
  end

  slot(:inner_block, doc: "Ring only: text beside it.")

  def progress(%{part: [_ | _], size: "xs"} = assigns), do: marks(assigns)
  def progress(%{part: [_ | _]} = assigns), do: parts(assigns)

  def progress(assigns) do
    max = max(assigns.max || 100, 0)
    value = assigns.value && assigns.value |> max(0) |> min(max)

    assigns = assign(assigns, max_now: max, value_now: value)

    if assigns.shape == "ring", do: ring(assigns), else: bar(assigns)
  end

  defp ring(assigns) do
    value = assigns.value_now || 0
    frac = if assigns.max_now == 0, do: 0.0, else: value / assigns.max_now

    assigns =
      assign(assigns,
        value_now: value,
        dash: "#{frac * @circumference} #{@circumference}",
        named?: !!assigns.label or assigns.inner_block != []
      )

    ~H"""
    <span
      class={Class.merge(["lui-progress-ring", @class])}
      data-size={@size}
      data-color={@color}
      role={@named? && "progressbar"}
      aria-label={@named? && (@label || Shared.translate("Progress"))}
      aria-valuemin={@named? && 0}
      aria-valuemax={@named? && @max_now}
      aria-valuenow={@named? && @value_now}
      aria-hidden={!@named? && "true"}
      {@rest}
    >
      <svg class="lui-progress-ring-svg" viewBox="0 0 36 36" fill="none" aria-hidden="true">
        <circle class="lui-progress-ring-track" cx="18" cy="18" r="14" />
        <circle class="lui-progress-ring-value" cx="18" cy="18" r="14" stroke-dasharray={@dash} />
      </svg>
      <span :if={@inner_block != []} class="lui-progress-ring-label">
        {render_slot(@inner_block)}
      </span>
    </span>
    """
  end

  # One picture for screen readers: a table has hundreds of these.
  defp marks(assigns) do
    ~H"""
    <span
      class={Class.merge(["lui-progress-marks", @class])}
      role="img"
      aria-label={@label || Shared.translate("Progress")}
      {@rest}
    ><i
      :for={part <- @part}
      class="lui-progress-part"
      data-color={part[:color] || "accent"}
      data-started={started?(part)}
      data-hollow={part[:hollow]}
    ></i></span>
    """
  end

  defp parts(assigns) do
    sum = assigns.part |> Enum.map(&(&1.value || 0)) |> Enum.sum()
    assigns = assign(assigns, :total, Enum.max([sum, assigns.max || 0, 1]))

    ~H"""
    <div
      class={Class.merge(["lui-progress-parts", @class])}
      role="group"
      aria-label={@label || Shared.translate("Progress")}
      data-legend={@legend}
      {@rest}
    >
      <div :if={@legend == "list"} class="lui-progress" data-size={@size} aria-hidden="true">
        <div
          :for={part <- @part}
          :if={(part.value || 0) > 0}
          class="lui-progress-part"
          data-color={part[:color] || "accent"}
          data-hollow={part[:hollow]}
          style={"width: #{part.value * 100 / @total}%"}
        >
          <.fill part={part} />
        </div>
      </div>
      <ul data-size={@legend != "list" && @size}>
        <li
          :for={part <- @part}
          :if={@legend == "list" || (part.value || 0) > 0}
          class="lui-progress-part"
          data-color={part[:color] || "accent"}
          data-started={@legend == "below" && started?(part)}
          data-hollow={part[:hollow]}
          title={@legend == "none" && words(part)}
          style={@legend != "list" && "width: #{part.value * 100 / @total}%"}
        >
          <.part_link part={part}>
            <span :if={@legend != "list"} class="lui-progress-bar" aria-hidden="true"><.fill part={
              part
            } /></span>
            <span :if={@legend != "list"} class={@legend == "none" && "lui-sr-only"}>
              {if @legend == "none", do: words(part), else: part.label}<span
                :if={@legend == "below" && part[:value_text]}
                class="lui-sr-only"
              >, {part.value_text}</span>
            </span>
            <%= if @legend == "list" do %>
              {part.label} <b>{amount(part)}</b>
            <% end %>
          </.part_link>
        </li>
      </ul>
    </div>
    """
  end

  defp fill(assigns) do
    ~H"""
    <i :for={{failed?, width} <- fills(@part)} data-failed={failed?} style={"width: #{width}%"}></i>
    """
  end

  defp fills(%{hollow: true}), do: []

  defp fills(%{value: value} = part) do
    if part[:done] || part[:failed],
      do: [{false, (part[:done] || 0) * 100 / value}, {true, (part[:failed] || 0) * 100 / value}],
      else: [{false, 100}]
  end

  defp started?(part), do: Enum.any?(fills(part), fn {_, width} -> width > 0 end)

  defp part_link(assigns) do
    ~H"""
    <button
      :if={@part[:on_click]}
      type="button"
      phx-click={@part.on_click}
      phx-value-label={@part.label}
    >
      {render_slot(@inner_block)}
    </button>
    <.link
      :if={!@part[:on_click] && (@part[:navigate] || @part[:patch] || @part[:href])}
      navigate={@part[:navigate]}
      patch={@part[:patch]}
      href={@part[:href]}
    >{render_slot(@inner_block)}</.link>
    <span :if={!(@part[:on_click] || @part[:navigate] || @part[:patch] || @part[:href])}>
      {render_slot(@inner_block)}
    </span>
    """
  end

  defp amount(%{value_text: text}) when is_binary(text), do: text

  defp amount(part),
    do: if(part[:done], do: "#{part.done} / #{part.value}", else: part.value || 0)

  defp words(part) do
    words = "#{part.label}: #{amount(part)}"

    if (part[:failed] || 0) > 0,
      do: words <> ", " <> Shared.translate("%{count} failed", count: part.failed),
      else: words
  end

  defp bar(assigns) do
    moving? = !!assigns.indeterminate or is_nil(assigns.value_now)

    width =
      unless moving?,
        do: "width: #{percent(assigns.value_now, assigns.max_now)}%"

    assigns = assign(assigns, moving?: moving?, width: width)

    ~H"""
    <div
      class={Class.merge(["lui-progress", @class])}
      role="progressbar"
      aria-label={@label || Shared.translate("Progress")}
      aria-valuemin="0"
      aria-valuemax={@max_now}
      aria-valuenow={!@moving? && @value_now}
      data-size={@size}
      data-color={@color}
      data-state={if @moving?, do: "indeterminate", else: "determinate"}
      data-shimmer={@shimmer && !@moving? && "true"}
      {@rest}
    >
      <div class="lui-progress-fill" style={@width} aria-hidden="true"></div>
    </div>
    """
  end

  # Rounded down, so only a finished task looks full.
  defp percent(_value, max) when max == 0, do: 0
  defp percent(value, max), do: trunc(value * 100 / max)
end
