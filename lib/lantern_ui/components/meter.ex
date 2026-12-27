defmodule LanternUI.Components.Meter do
  @moduledoc """
  `meter/1` shows how much of something there is: storage in use, battery left, a score.
  For work that gets done, use `progress/1`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}

  @doc """
  A bar that is as full as the value.

      <.meter value={68} label="Battery" />
      <.meter value={7.2} max={14} label="Acidity" value_text="pH 7.2" />

  With `low` and `high` the bar says if the value is good. `optimum` is the best value: in the
  same part of the range the bar is green, one part away it is yellow, two parts away red.

      <.meter value={92} low={60} high={85} optimum={0} label="Disk space in use" />

  With `quiet` the bar is grey while all is well, so that only what is nearly full has a color.
  `target` marks the number to reach or to stay under:

      <.meter value={62} high={90} max={100} optimum={0} quiet label="Disk of staging" />
      <.meter value={81} target={85} quiet label="Runs that passed the first time" />

  Where the color says what is measured and not how good it is, give it one, and maybe a
  `variant`: such bars under each other, with the same `max`, compare parts of one thing.

      <.meter value={17} max={17} color="info" variant="striped" label="Checks" value_text="17m" />
      <.meter value={13} max={17} color="neutral" label="Thinking" value_text="13m" />

  The bar has no text, so show the number or the state next to it as well.

  With `shape="ring"` it is a small circle, for one more number in a quiet place: how much an
  agent has in its memory, how many seats are taken. It is grey until the value is not good.
  A `tooltip` around it has the words, on hover, focus and a tap:

      <.tooltip value="124k of 200k tokens. Over that, the oldest messages are left out.">
        <.meter
          shape="ring"
          value={124}
          max={200}
          low={160}
          high={190}
          optimum={0}
          label="Context in use"
          value_text="124k of 200k tokens"
        />
      </.tooltip>
  """
  attr(:shape, :string, default: "bar", values: ~w(bar ring), doc: "A track or a circle.")
  attr(:value, :any, required: true, doc: "The number to show.")
  attr(:min, :any, default: 0, doc: "Number of an empty bar.")
  attr(:max, :any, default: 100, doc: "Number of a full bar.")
  attr(:low, :any, default: nil, doc: "Numbers under this are in the low part.")
  attr(:high, :any, default: nil, doc: "Numbers over this are in the high part.")

  attr(:optimum, :any,
    default: nil,
    doc: "The best number. Without it: halfway between `min` and `max`."
  )

  attr(:quiet, :boolean,
    default: false,
    doc: "Grey instead of green while the value is good. Yellow and red stay."
  )

  attr(:color, :string,
    default: nil,
    values: [nil | ~w(neutral primary accent info success warning danger)],
    doc: "A color of its own, instead of one for how good the value is. Not on a ring."
  )

  attr(:variant, :string,
    default: nil,
    values: [nil | ~w(solid soft striped outline)],
    doc: "How the `color` is drawn."
  )

  attr(:target, :any, default: nil, doc: "A number to mark on the bar. Not on a ring.")
  attr(:label, :string, default: nil, doc: "Name for screen readers. Without it: `Meter`.")

  attr(:value_text, :string,
    default: nil,
    doc: "The value in words for screen readers, when the bare number says too little."
  )

  attr(:size, :string,
    default: "md",
    values: ~w(sm md lg),
    doc: "Height of the bar, or width of the ring (16, 20 and 28 px)."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def meter(assigns) do
    # A ring has only the colors of its state.
    assigns = if assigns.shape == "ring", do: assign(assigns, color: nil), else: assigns

    assigns =
      assign(assigns,
        percent: percent(assigns.value, assigns.min, assigns.max),
        goal: is_number(assigns.target) && percent(assigns.target, assigns.min, assigns.max),
        state: if(!assigns.color, do: state(assigns))
      )

    ~H"""
    <div
      class={Class.merge([if(@shape == "ring", do: "lui-meter-ring", else: "lui-meter"), @class])}
      role="meter"
      aria-label={@label || Shared.translate("Meter")}
      aria-valuemin={@min}
      aria-valuemax={@max}
      aria-valuenow={@value}
      aria-valuetext={
        @value_text ||
          (@goal && Shared.translate("%{value}, target %{target}", value: @value, target: @target))
      }
      data-size={@size}
      data-state={@state}
      data-quiet={@quiet && !@color}
      {@rest}
    >
      <div
        :if={@shape != "ring" && @percent > 0}
        class={["lui-meter-fill", @color && "lui-time-bar"]}
        data-color={@color}
        data-variant={@color && @variant}
        style={"width: #{@percent}%"}
      >
      </div>
      <span
        :if={@shape != "ring" && @goal}
        class="lui-meter-target"
        style={"inset-inline-start: #{@goal}%"}
      ></span>
      <svg
        :if={@shape == "ring"}
        viewBox="0 0 16 16"
        fill="none"
        stroke-width="2"
        aria-hidden="true"
      >
        <circle cx="8" cy="8" r="6.75" />
        <circle cx="8" cy="8" r="6.75" pathLength="100" stroke-dasharray={"#{@percent} 100"} />
      </svg>
    </div>
    """
  end

  defp percent(value, min, max)
       when is_number(value) and is_number(min) and is_number(max) and max > min do
    ((value - min) / (max - min) * 100) |> max(0.0) |> min(100.0) |> Float.round(2)
  end

  defp percent(_, _, _), do: 0

  # As in HTML's `<meter>`: how many parts of the range the value is away from the optimum.
  defp state(%{low: low, high: high} = assigns) when is_number(low) or is_number(high) do
    optimum = assigns.optimum || (assigns.min + assigns.max) / 2

    case abs(part(assigns.value, low, high) - part(optimum, low, high)) do
      0 -> "optimal"
      1 -> "suboptimal"
      2 -> "critical"
    end
  end

  defp state(_assigns), do: nil

  defp part(value, low, _high) when is_number(low) and value < low, do: 1
  defp part(value, _low, high) when is_number(high) and value > high, do: 3
  defp part(_value, _low, _high), do: 2
end
