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
  """
  attr(:shape, :string, default: "bar", values: ~w(bar ring), doc: "A track or a circle.")
  attr(:value, :any, default: nil, doc: "Amount done, a number from 0 to `max`.")
  attr(:max, :any, default: nil, doc: "Amount that is all of it. 100 when not given.")

  attr(:indeterminate, :boolean,
    default: false,
    doc: "Bar only: moving, even with a `value`."
  )

  attr(:size, :string,
    default: "md",
    values: ~w(sm md lg),
    doc: "Height of the bar, or width of the ring (28, 40 and 48 px)."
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

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "Ring only: text beside it.")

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
