defmodule LanternUI.Components.Stat do
  @moduledoc """
  `stat_card/1` is one number with its label, and `stat_grid/1` is a row of them.

  You work out and format the numbers. These only show them.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Deprecated
  alias LanternUI.Shared

  @colors ~w(neutral info success warning danger promo)

  @doc """
  One metric.

      <.stat_card label="Open orders" value={42} />

  `color` tints the card and its trend line. `navigate`, `patch` or `href` makes the whole
  card a link.

      <.stat_card
        label="Error rate"
        value="2.8%"
        subtitle="Up 1.2 points this week"
        color="danger"
        sparkline_series={[1, 1, 2, 3]}
        navigate="/errors"
      />
  """
  attr(:id, :string, default: nil, doc: "Element id.")
  attr(:label, :string, required: true, doc: "What the number is.")
  attr(:value, :any, required: true, doc: "The number, formatted.")

  attr(:icon, :string,
    default: nil,
    doc: "A `hero-*` class from your app, shown beside the label."
  )

  attr(:subtitle, :string, default: nil, doc: "A quiet line under the value.")

  attr(:color, :string,
    default: "neutral",
    values: @colors,
    doc: "What the number means. `neutral` is a plain card."
  )

  attr(:sparkline_series, :list, default: nil, doc: "Numbers for a trend line, oldest first.")

  attr(:sparkline_label, :string,
    default: nil,
    doc: "Says what the trend shows. Without it the line is hidden from screen readers."
  )

  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Patch the current LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(download rel target),
    doc: "HTML and `phx-*` attributes for the card or link."
  )

  slot(:sparkline, doc: "Your own chart, instead of `sparkline_series`.")

  def stat_card(assigns) do
    assigns = legacy_href(assigns)
    # The plain card carries no color at all.
    assigns = assign(assigns, :color, assigns.color != "neutral" && assigns.color)

    # Generated here: the id is not marked as changed, so a patch keeps the chart.
    assigns =
      Shared.put_id(assigns, :spark_id, assigns.id && "#{assigns.id}-spark", "stat-spark")

    ~H"""
    <.frame
      id={@id}
      class={@class}
      color={@color}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      rest={@rest}
    >
      <div class="lui-dt-stat-head">
        <span class="lui-dt-stat-label">{@label}</span>
        <span :if={@icon} class={["lui-dt-stat-icon", @icon]} aria-hidden="true"></span>
      </div>
      <span class="lui-dt-stat-value">{@value}</span>
      <div
        :if={@sparkline != [] or @sparkline_series not in [nil, []]}
        class="lui-dt-stat-sparkline"
        role={@sparkline_label && "img"}
        aria-label={@sparkline_label}
        aria-hidden={!@sparkline_label && "true"}
      >
        <%= if @sparkline != [] do %>
          {render_slot(@sparkline)}
        <% else %>
          <LanternUI.Charts.sparkline id={@spark_id} series={@sparkline_series} color="currentColor" />
        <% end %>
      </div>
      <span :if={@subtitle} class="lui-dt-stat-sub">{@subtitle}</span>
    </.frame>
    """
  end

  # The card's box: a `div`, or a link when it has somewhere to go.
  defp frame(%{navigate: nil, patch: nil, href: nil} = assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-dt-stat", "lui-dt-stat-static", @class])}
      data-color={@color}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  defp frame(assigns) do
    ~H"""
    <.link
      id={@id}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      class={Class.merge(["lui-dt-stat", @class])}
      data-color={@color}
      {@rest}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  # Until 1.0, a `href` with an app path keeps navigating inside the LiveView, as it always did.
  # A download or another tab is the browser's work.
  defp legacy_href(%{href: "/" <> path, navigate: nil, patch: nil} = assigns) do
    if String.starts_with?(path, "/") || assigns.rest[:download] || assigns.rest[:target] do
      assigns
    else
      Deprecated.once(
        :stat_href,
        ~s|stat_card/1: href="/#{path}" navigates inside the LiveView only until 1.0; use navigate instead|
      )

      assign(assigns, navigate: assigns.href, href: nil)
    end
  end

  defp legacy_href(assigns), do: assigns

  @doc """
  Metrics in a row that wraps. It draws nothing when it has no `:stat`.

      <.stat_grid>
        <:stat label="Open" value={@open} navigate="/orders?status=open" />
        <:stat label="Shipped" value={@shipped} color="success" />
      </.stat_grid>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :stat, doc: "One metric, with `stat_card/1`'s attributes. Its content replaces `value`." do
    attr(:id, :string, doc: "Element id.")
    attr(:label, :string, required: true, doc: "What the number is.")
    attr(:value, :any, doc: "The number, formatted.")
    attr(:icon, :string, doc: "A `hero-*` class from your app.")
    attr(:subtitle, :string, doc: "A quiet line under the value.")
    attr(:color, :string, doc: "What the number means.")
    attr(:sparkline_series, :list, doc: "Numbers for a trend line.")
    attr(:sparkline_label, :string, doc: "Says what the trend shows.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Patch the current LiveView.")
    attr(:href, :string, doc: "Load a page.")
    attr(:class, :any, doc: "Extra classes.")
  end

  def stat_grid(assigns) do
    ~H"""
    <div :if={@stat != []} class={Class.merge(["lui-dt-stats", "lui-stat-grid", @class])} {@rest}>
      <.stat_card
        :for={stat <- @stat}
        id={stat[:id]}
        label={stat[:label]}
        value={if stat[:inner_block], do: render_slot(stat), else: stat[:value]}
        icon={stat[:icon]}
        subtitle={stat[:subtitle]}
        color={stat[:color]}
        sparkline_series={stat[:sparkline_series]}
        sparkline_label={stat[:sparkline_label]}
        navigate={stat[:navigate]}
        patch={stat[:patch]}
        href={stat[:href]}
        class={stat[:class]}
      />
    </div>
    """
  end
end
