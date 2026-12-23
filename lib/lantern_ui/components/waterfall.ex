defmodule LanternUI.Components.Waterfall do
  @moduledoc """
  `waterfall/1` shows how long things took and when, as bars on one axis: the steps of a build,
  the calls of a request. For what happened in order, without lengths, use `timeline/1`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Deprecated, Shared}

  @doc """
  The axis, with a `waterfall_lane/1` for each thing.

      <.waterfall
        label="Step"
        ticks={[%{label: "0s", pct: 0}, %{label: "30s", pct: 50}, %{label: "60s", pct: 100}]}
      >
        <.waterfall_lane label="Build" status="done" left={0} width={40} bar_label="24s" />
        <.waterfall_lane label="Test" status="active" left={40} width={35} bar_label="21s" />
        <.waterfall_lane label="Deploy" status="pending" queued bar_label="Waiting" />
      </.waterfall>

  You do the math: `pct`, `left` and `width` are percentages of the same axis, and the texts are
  yours. The component keeps the ticks and the bars in line.

  `--lui-waterfall-label-w` sets the width of the names, `--lui-waterfall-active` the color of
  what is running.
  """
  attr(:ticks, :list,
    default: [],
    doc: "Marks on the axis: `%{label: \"30s\", pct: 50}`, each with a line behind the bars."
  )

  attr(:label, :string,
    default: nil,
    doc: "What the lanes are. Heads the names, and names the list."
  )

  attr(:id, :string, default: nil, doc: "Element id.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The `waterfall_lane/1`s.")

  def waterfall(assigns) do
    ~H"""
    <div id={@id} class={Class.merge(["lui-waterfall", @class])} {@rest}>
      <div class="lui-waterfall-ruler" aria-hidden="true">
        <span class="lui-waterfall-ruler-label">{@label}</span>
        <div class="lui-waterfall-ruler-track">
          <span :for={tick <- @ticks} class="lui-waterfall-tick" style={"left: #{tick.pct}%;"}>
            <span class="lui-waterfall-tick-label">{tick.label}</span>
          </span>
        </div>
      </div>
      <div class="lui-waterfall-body">
        <div class="lui-waterfall-grid" aria-hidden="true">
          <span :for={tick <- @ticks} class="lui-waterfall-gridline" style={"left: #{tick.pct}%;"}></span>
        </div>
        <ol class="lui-waterfall-lanes" aria-label={@label}>
          {render_slot(@inner_block)}
        </ol>
      </div>
    </div>
    """
  end

  @doc """
  One name with its bar.

      <.waterfall_lane
        label="Build"
        status="danger"
        status_label="Failed after two tries"
        left={12.5}
        width={30}
        bar_label="1m 4s"
        navigate="/runs/1/build"
      >
        <:icon><.icon name="x-mark" /></:icon>
      </.waterfall_lane>

  With `navigate`, `patch` or `href` the whole lane is a link. A screen reader hears the name,
  the status and `bar_label`.
  """
  attr(:label, :string, required: true, doc: "Name of the lane.")
  attr(:left, :any, default: 0, doc: "Where the bar starts, as a percentage of the axis.")
  attr(:width, :any, default: 0, doc: "Length of the bar, as a percentage of the axis.")
  attr(:bar_label, :string, default: nil, doc: "Text in the bar, such as how long it took.")

  attr(:status, :string,
    default: "neutral",
    values: ~w(done active pending danger warning neutral),
    doc: "Color of the bar."
  )

  attr(:status_label, :string,
    default: nil,
    doc: "The status in words, for screen readers. Without it: `Done`, `Running`, `Failed`, …"
  )

  attr(:queued, :boolean,
    default: false,
    doc: "It has not started, so it has no place on the axis. Draws a dashed box at the end."
  )

  attr(:at, :string, default: nil, doc: "A quiet line under the name, such as the start time.")
  attr(:selected, :boolean, default: false, doc: "Marks the lane that is shown elsewhere.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Patch the current LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:icon, doc: "Icon before the name.")
  slot(:inner_block, doc: "More after the name, such as a badge.")

  def waterfall_lane(assigns) do
    assigns = %{assigns | status: Deprecated.string(assigns.status, "waterfall_lane status")}

    ~H"""
    <li
      class={Class.merge(["lui-waterfall-lane", @class])}
      data-status={@status}
      data-selected={@selected && "true"}
      {@rest}
    >
      <.lane navigate={@navigate} patch={@patch} href={@href} selected={@selected}>
        <span class="lui-waterfall-lane-label">
          <span class="lui-waterfall-lane-name">
            <span :if={@icon != []} class="lui-waterfall-lane-icon">{render_slot(@icon)}</span>
            {@label}
            <span class="lui-sr-only">{@status_label || status_text(@status)}</span>
          </span>
          <span :if={@at} class="lui-waterfall-lane-at">{@at}</span>
          <span :if={@inner_block != []} class="lui-waterfall-lane-extra">
            {render_slot(@inner_block)}
          </span>
        </span>
        <span class="lui-waterfall-lane-track">
          <%!-- 0.4% keeps a very short bar visible. --%>
          <span
            class="lui-waterfall-bar"
            data-queued={@queued && "true"}
            style={!@queued && "left: #{@left}%; width: #{max(@width, 0.4)}%;"}
            title={@bar_label}
          >
            <span class="lui-waterfall-bar-label">{@bar_label}</span>
          </span>
        </span>
      </.lane>
    </li>
    """
  end

  defp lane(%{navigate: nil, patch: nil, href: nil} = assigns) do
    ~H"""
    <div class="lui-waterfall-lane-inner">{render_slot(@inner_block)}</div>
    """
  end

  defp lane(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      patch={@patch}
      href={@href}
      class="lui-waterfall-lane-inner"
      aria-current={@selected && "true"}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  defp status_text("done"), do: Shared.translate("Done")
  defp status_text("active"), do: Shared.translate("Running")
  defp status_text("pending"), do: Shared.translate("Waiting")
  defp status_text("danger"), do: Shared.translate("Failed")
  defp status_text("warning"), do: Shared.translate("Warning")
  defp status_text(_neutral), do: nil
end
