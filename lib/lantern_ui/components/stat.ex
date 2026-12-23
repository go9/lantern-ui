defmodule LanternUI.Components.Stat do
  @moduledoc """
  `stat_card/1` is one number with its label, and `stat_grid/1` is a row of them.

  You work out and format the numbers. These only show them.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.InfoTip

  @colors ~w(neutral info success warning danger promo)

  @doc """
  One metric.

      <.stat_card label="Open orders" value={42} />

  `color` tints the card and its trend line. `navigate`, `patch` or `href` makes the whole
  card a link.

      <.stat_card
        label="Error rate"
        value="2.8%"
        description="Up 1.2 points this week"
        color="danger"
        sparkline_series={[1, 1, 2, 3]}
        navigate="/errors"
      />

  `hint` explains the number behind an "i", and what you write inside goes under it, such as
  whether it is good:

      <.stat_card label="On time" value="93%" hint="Parcels at the door before 6 pm." description="Target: 90%">
        <.badge size="sm" color="success">On target</.badge>
      </.stat_card>
  """
  attr(:id, :string, default: nil, doc: "Element id.")
  attr(:label, :string, required: true, doc: "What the number is.")
  attr(:value, :any, required: true, doc: "The number, formatted.")

  attr(:icon, :string,
    default: nil,
    doc: "A `hero-*` class from your app, shown beside the label."
  )

  attr(:description, :string, default: nil, doc: "A quiet line under the value.")

  attr(:hint, :string,
    default: nil,
    doc: "An explanation behind an \"i\" beside the label. Not on a card that is a link."
  )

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

  slot(:inner_block, doc: "Under everything else, such as a badge.")
  slot(:sparkline, doc: "Your own chart, instead of `sparkline_series`.")

  def stat_card(assigns) do
    assigns = Shared.legacy_href(assigns, "stat_card")
    # The plain card carries no color at all.
    assigns = assign(assigns, :color, assigns.color != "neutral" && assigns.color)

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
        <InfoTip.info_tip
          :if={@hint && !(@navigate || @patch || @href)}
          id={@id && "#{@id}-hint"}
          label={Shared.translate("About %{name}", name: @label)}
        >
          {@hint}
        </InfoTip.info_tip>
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
          <LanternUI.Charts.sparkline series={@sparkline_series} style="color: inherit" />
        <% end %>
      </div>
      <span :if={@description} class="lui-dt-stat-sub">{@description}</span>
      <div :if={@inner_block != []} class="lui-dt-stat-more">{render_slot(@inner_block)}</div>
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
    attr(:description, :string, doc: "A quiet line under the value.")
    attr(:hint, :string, doc: "An explanation behind an \"i\" beside the label.")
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
        description={stat[:description]}
        hint={stat[:hint]}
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
