defmodule LanternUI.Components.Stat do
  @moduledoc """
  `stat_card/1` is one number with its label, and `stat_grid/1` is a row of them.

  You work out and format the numbers. These only show them.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.{InfoTip, Progress}

  @colors ~w(neutral primary info success warning danger promo)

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

  With `on_click` the card is a button. `pressed` says that what it stands for is chosen:

      <.stat_card label="Late" value={@late} on_click="filter" pressed={@filter == "Late"} />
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
    doc: "An explanation behind an \"i\" beside the label. Not on a card that can be pressed."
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

  attr(:muted, :boolean, default: false, doc: "Quiet, without its color: nothing to see here.")

  attr(:progress, :any,
    default: nil,
    doc: "How much of a limit it is, from 0 to 100: a short bar beside the `description`."
  )

  attr(:on_click, :any, default: nil, doc: "Event, sent with the `label`, or a `JS` command.")

  attr(:pressed, :boolean,
    default: nil,
    doc: "Whether it is chosen, for a card with `on_click` or a link."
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
    color = !assigns.muted && assigns.color != "neutral" && assigns.color
    press? = !!(assigns.on_click || assigns.navigate || assigns.patch || assigns.href)
    assigns = assign(assigns, color: color, press?: press?)

    ~H"""
    <.frame
      id={@id}
      class={@class}
      color={@color}
      label={@label}
      muted={@muted}
      on_click={@on_click}
      pressed={@pressed}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      rest={@rest}
    >
      <div class="lui-dt-stat-head">
        <span class="lui-dt-stat-label">{@label}</span>
        <InfoTip.info_tip
          :if={@hint && !@press?}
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
      <Progress.progress
        :if={@progress}
        size="xs"
        value={@progress}
        class="lui-dt-stat-bar"
        aria-hidden="true"
      />
      <div :if={@inner_block != []} class="lui-dt-stat-more">{render_slot(@inner_block)}</div>
    </.frame>
    """
  end

  # The card's box: a button, a `div`, or a link when it has somewhere to go.
  defp frame(%{on_click: click} = assigns) when not is_nil(click) do
    ~H"""
    <button
      type="button"
      id={@id}
      class={Class.merge(["lui-dt-stat", @class])}
      data-color={@color}
      data-muted={@muted}
      phx-click={@on_click}
      phx-value-label={@label}
      aria-pressed={!is_nil(@pressed) && to_string(@pressed)}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  defp frame(%{navigate: nil, patch: nil, href: nil} = assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-dt-stat", "lui-dt-stat-static", @class])}
      data-color={@color}
      data-muted={@muted}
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
      data-muted={@muted}
      aria-current={@pressed && "true"}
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

  With `variant="strip"` they are one instrument above a list, equally wide, always all of them and
  in the same order. The number has the color, a 0 is quiet by itself, and each can filter the list:

      <.stat_grid variant="strip" aria-label="Readings">
        <:stat
          label="Late"
          value={@late}
          description="oldest 14 days"
          color="danger"
          on_click="filter"
          pressed={@filter == "Late"}
        />
        <:stat label="Spent today" value="$12.40" description="alert at $25" progress={50} navigate="/spend" />
      </.stat_grid>

  On a phone they stand in rows of four, without the descriptions.
  """
  attr(:variant, :string,
    default: "cards",
    values: ~w(cards strip),
    doc: "`strip` is one line of equal parts, with the color on the number."
  )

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
    attr(:muted, :boolean, doc: "Quiet, without its color. In a strip a 0 is, without it.")
    attr(:progress, :any, doc: "How much of a limit it is, from 0 to 100.")
    attr(:on_click, :any, doc: "Event, sent with the `label`, or a `JS` command.")
    attr(:pressed, :boolean, doc: "Whether it is chosen.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Patch the current LiveView.")
    attr(:href, :string, doc: "Load a page.")
    attr(:class, :any, doc: "Extra classes.")
  end

  def stat_grid(assigns) do
    ~H"""
    <div
      :if={@stat != [] and @variant == "strip"}
      class={Class.merge(["lui-stat-grid", "lui-stat-strip", @class])}
      role="group"
      {@rest}
    >
      <div class="lui-dt-stats"><.cards stat={@stat} strip /></div>
    </div>
    <div
      :if={@stat != [] and @variant != "strip"}
      class={Class.merge(["lui-dt-stats", "lui-stat-grid", @class])}
      {@rest}
    >
      <.cards stat={@stat} strip={false} />
    </div>
    """
  end

  attr(:stat, :list, required: true)
  attr(:strip, :boolean, required: true)

  defp cards(assigns) do
    ~H"""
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
      muted={quiet?(stat, @strip)}
      progress={stat[:progress]}
      on_click={stat[:on_click]}
      pressed={stat[:pressed]}
      navigate={stat[:navigate]}
      patch={stat[:patch]}
      href={stat[:href]}
      class={stat[:class]}
    />
    """
  end

  defp quiet?(%{muted: muted}, _strip) when is_boolean(muted), do: muted
  defp quiet?(stat, strip), do: strip and stat[:value] in [0, "0"]
end
