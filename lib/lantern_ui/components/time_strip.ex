defmodule LanternUI.Components.TimeStrip do
  @moduledoc """
  `time_strip/1` shows one run in one line: its steps, and under them what it was busy with. People
  drag over it to choose a part of the time.

  For steps under each other, each with its own bar, use `waterfall/1`. For many runs on one axis
  that people zoom, use `gantt/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Gantt, only: [gantt_key: 1]

  alias LanternUI.{Class, Shared}
  alias Phoenix.LiveView.JS

  @doc """
  The strip. Every time in it is a `DateTime`.

      <.time_strip
        id="build"
        label="The build in time"
        from={@from}
        to={@to}
        steps={[
          %{label: "Compile", text: "2m", from: @from, to: @compiled, color: "success"},
          %{label: "Test", text: "3m", from: @compiled, to: @to, color: "danger", tip: "Test, 3m, failed"}
        ]}
        bars={[%{from: @from, to: @compiled, color: "info", tip: "mix compile, 2m"}]}
      />

  A step is a map with a `label`, `from` and `to`, and maybe a `text` such as how long it took, a
  `color`, and a `tip`: the words on hover and for screen readers. Without a `tip` those are the
  label and the text. In a narrow step the text hides, then the label.

  A bar is a map with `from` and `to`, and maybe a `color`, a `variant`, a `tip` and `navigate`,
  `patch` or `href`. Bars are a drawing: screen readers and the keyboard pass them by, so what they
  say and where they lead must also be on the page in words, such as in a `log_view/1`.

  `color` is `neutral`, `primary`, `accent`, `info`, `success`, `warning` or `danger`, and
  `variant` is `solid`, `soft`, `striped` or `outline`, as in `gantt/1`.

  With `on_range` people drag over the strip or press a step. The event gets
  `%{"from" => iso8601, "to" => iso8601}`, both `nil` when they press the chosen step again. Keep
  the part and give it back as `range`. While the last step still runs its end moves, so remember
  which step it was and give its new times:

      <.time_strip
        id="build"
        label="The build in time"
        from={@from}
        to={@to}
        steps={@steps}
        range={@range}
        on_range="range"
      >
        <:trailing color="warning">Your review <small>2h</small></:trailing>
        <:legend color="info">Commands <b>2m</b></:legend>
        <:legend color="info" variant="striped">Checks <b>3m</b></:legend>
      </.time_strip>
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:label, :string, required: true, doc: "Name of the strip for screen readers.")
  attr(:from, :any, required: true, doc: "Where the strip starts.")
  attr(:to, :any, required: true, doc: "Where it ends: now, for what still runs.")
  attr(:steps, :list, default: [], doc: "The steps, see above.")
  attr(:bars, :list, default: [], doc: "The bars under the steps, see above.")
  attr(:range, :any, default: nil, doc: "`{from, to}` of the chosen part.")
  attr(:on_range, :string, default: nil, doc: "Event with `from` and `to` of a chosen part.")

  attr(:axis, :boolean,
    default: true,
    doc: "Clock times below, in the reader's own zone."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, and `phx-target` for `on_range`.")

  slot :trailing, doc: "After the end and not to scale, such as a wait that is still going on." do
    attr(:color, :string, doc: "Its color.")
  end

  slot :legend, doc: "What a kind of bar means." do
    attr(:color, :string, doc: "The color of the bar.")
    attr(:variant, :string, doc: "The variant of the bar.")
  end

  def time_strip(assigns) do
    %{from: from, to: to, range: range} = assigns
    all = max(DateTime.diff(to, from, :millisecond), 1)

    assigns =
      assigns
      |> Shared.put_target()
      |> assign(
        place: &place(&1, &2, from, all),
        axis: assigns.axis != false,
        chosen?:
          &(range != nil and same?(&1.from, elem(range, 0)) and same?(&1.to, elem(range, 1)))
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-time-strip", @class])}
      role="group"
      aria-label={@label}
      phx-hook={(@axis || @on_range) && "LanternTimeStrip"}
      data-from={DateTime.to_unix(@from, :millisecond)}
      data-to={DateTime.to_unix(@to, :millisecond)}
      data-on-range={@on_range}
      {@rest}
    >
      <div class="lui-time-strip-line">
        <div class="lui-time-strip-run" data-part="run">
          <ol class="lui-time-strip-steps">
            <li
              :for={step <- @steps || []}
              data-color={step[:color]}
              style={@place.(step.from, step.to)}
              title={words(step)}
            >
              <button
                :if={@on_range}
                type="button"
                aria-pressed={to_string(@chosen?.(step))}
                phx-click={choose(@on_range, @target, !@chosen?.(step) && step)}
              ><.step step={step} /></button>
              <span :if={!@on_range}><.step step={step} /></span>
            </li>
          </ol>
          <div :if={@bars not in [nil, []]} class="lui-time-strip-bars" aria-hidden="true">
            <%= for bar <- @bars do %>
              <.link
                :if={linked?(bar)}
                class="lui-time-bar"
                tabindex="-1"
                draggable="false"
                title={bar[:tip]}
                data-color={bar[:color]}
                data-variant={bar[:variant]}
                style={@place.(bar.from, bar.to)}
                {Map.take(bar, [:navigate, :patch, :href])}
              >{nil}</.link>
              <i
                :if={!linked?(bar)}
                class="lui-time-bar"
                title={bar[:tip]}
                data-color={bar[:color]}
                data-variant={bar[:variant]}
                style={@place.(bar.from, bar.to)}
              ></i>
            <% end %>
          </div>
          <b
            :if={@range}
            class="lui-time-strip-range"
            style={@place.(elem(@range, 0), elem(@range, 1))}
          ></b>
          <div :if={@on_range} id={"#{@id}-drag"} phx-update="ignore">
            <b class="lui-time-strip-range" data-part="drag" hidden></b>
          </div>
        </div>
        <div :for={slot <- @trailing} class="lui-time-strip-trailing" data-color={slot[:color]}>
          {render_slot(slot)}
        </div>
      </div>
      <div
        :if={@axis}
        id={"#{@id}-axis"}
        class="lui-time-strip-axis"
        data-part="axis"
        phx-update="ignore"
        aria-hidden="true"
      >
      </div>
      <.gantt_key :if={@legend != []} class="lui-gantt-key" legend={@legend} />
    </div>
    """
  end

  attr(:step, :map, required: true)

  defp step(assigns) do
    ~H"""
    <span class="lui-sr-only">{words(@step)}</span>
    <span aria-hidden="true">{@step.label}</span>
    <small :if={@step[:text]} aria-hidden="true">{@step.text}</small>
    """
  end

  defp words(step),
    do: step[:tip] || [step.label, step[:text]] |> Enum.filter(& &1) |> Enum.join(", ")

  defp choose(event, target, step) do
    value = if step, do: %{from: iso(step.from), to: iso(step.to)}, else: %{from: nil, to: nil}
    JS.push(event, if(target, do: [value: value, target: target], else: [value: value]))
  end

  defp iso(at), do: DateTime.to_iso8601(at)

  defp linked?(bar), do: !!(bar[:navigate] || bar[:patch] || bar[:href])

  defp same?(a, b), do: DateTime.compare(a, b) == :eq

  # Kept inside the strip: a clock that is a little off must not draw beyond its ends.
  defp place(at, to, from, all) do
    left = percent(at, from, all)
    "left:#{left}%;width:#{Float.round(percent(to, from, all) - left, 3) |> max(0.0)}%"
  end

  defp percent(at, from, all),
    do:
      (DateTime.diff(at, from, :millisecond) / all * 100)
      |> max(0.0)
      |> min(100.0)
      |> Float.round(3)
end
