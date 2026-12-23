defmodule LanternUI.Components.Tabs do
  @moduledoc """
  `tabs_list/1` switches between views of one thing. The server keeps the open tab in an
  assign: each tab is a button with `phx-click`, or a link with `patch`, `navigate` or
  `href`. `tabs/1` wraps the list and its `tabs_panel/1`s.

  The `LanternTabs` hook gives the list one tab stop, moves between tabs with the arrow,
  Home and End keys, and ties each tab to its panel.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  Wraps a `tabs_list/1` and the panels it switches.

      <.tabs id="ticket">
        <.tabs_list active_tab={@tab} aria-label="Ticket">
          <:tab name="activity" phx-click="tab">Activity</:tab>
          <:tab name="files" phx-click="tab">Files <.badge size="sm">2</.badge></:tab>
        </.tabs_list>
        <.tabs_panel name="activity" active={@tab == "activity"}>Tom moved it to Doing.</.tabs_panel>
        <.tabs_panel name="files" active={@tab == "files"}>report.pdf</.tabs_panel>
      </.tabs>

  A button tab sends its `name` as `params["tab"]`.
  """
  attr(:id, :string, default: nil, doc: "Element id for the tabs root.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "tabs_list and tabs_panel children.")

  def tabs(assigns) do
    ~H"""
    <div id={@id} class={Class.merge(["lui-tabs", @class])} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  The row of tabs. It works on its own, without `tabs/1` or panels.

  Links keep the open tab in the address, so it can be shared:

      <.tabs_list active_tab={@scope} aria-label="Orders">
        <:tab name="all" patch={~p"/orders"}>All</:tab>
        <:tab name="open" patch={~p"/orders?scope=open"}>Open</:tab>
      </.tabs_list>

  When the list only chooses a value and has no panels, make it a radio group:

      <.tabs_list active_tab={@period} size="sm" role="radiogroup" aria-label="Period">
        <:tab name="day" phx-click="period">Day</:tab>
        <:tab name="week" phx-click="period">Week</:tab>
      </.tabs_list>
  """
  attr(:id, :string, default: nil, doc: "Stable id. A unique id is generated when omitted.")

  attr(:active_tab, :string,
    default: nil,
    doc: "`name` of the open tab. `nil` leaves the choice to the browser."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Event sent with `%{\"id\" => id, \"value\" => name}` when a person picks a tab."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Name of a bubbling DOM `CustomEvent` dispatched on selection."
  )

  attr(:variant, :string,
    default: "segmented",
    values: ~w(segmented underline),
    doc: "`segmented` is a pill group; `underline` is text tabs on a line."
  )

  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "Tab height.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the list.")
  attr(:rest, :global, doc: "`aria-label` first of all, and any HTML or `phx-*` attribute.")

  slot :tab,
    required: true,
    doc: "One tab: a link with `patch`, `navigate` or `href`, else a button." do
    attr(:name, :string, doc: "Stable tab key; matched against `active_tab`.")
    attr(:patch, :string, doc: "LiveView patch URL; renders the tab as a link.")
    attr(:navigate, :string, doc: "LiveView navigate URL; renders the tab as a link.")
    attr(:href, :any, doc: "External or full-page href; renders the tab as a link.")
    attr(:disabled, :boolean, doc: "Dims the tab, which then cannot be chosen or focused.")
    attr(:class, :any, doc: "Extra classes on this tab.")
    attr(:"phx-click", :string, doc: "LiveView event of a button tab.")
    attr(:"phx-value-tab", :string, doc: "Value sent as `params[\"tab\"]`; defaults to `name`.")

    attr(:"phx-value-segment", :string,
      doc: "Sent as `params[\"segment\"]` instead, for the deprecated `segmented/1`."
    )

    attr(:"phx-target", :any, doc: "LiveView target for the click event.")
  end

  slot(:inner_block, doc: "Extra content at the end of the list.")

  def tabs_list(assigns) do
    rest = assigns.rest
    radio? = radiogroup?(rest)
    variant = assigns.variant || "segmented"
    segmented? = variant == "segmented"
    # Zag's tab machine only knows role=tab; radio groups stay on the plain keyboard hook.
    zag? = not radio?

    # The one tab stop: the open tab, else the first that can be chosen.
    tabs = Enum.with_index(assigns.tab)
    enabled = Enum.reject(tabs, fn {tab, _} -> tab[:disabled] end)

    stop =
      Enum.find(enabled, List.first(enabled), fn {tab, _} -> tab[:name] == assigns.active_tab end)

    items =
      Enum.map(tabs, fn {tab, index} ->
        active? = tab[:name] == assigns.active_tab

        {tab,
         %{
           active?: active?,
           link?: !tab[:disabled] && (tab[:patch] || tab[:navigate] || tab[:href]),
           tabindex: if(match?({_, ^index}, stop), do: "0", else: "-1"),
           class:
             Class.merge([
               "lui-tab",
               segmented? && "lui-segmented-item",
               active? && "lui-tab-active",
               segmented? && active? && "lui-segmented-item-active",
               tab[:class]
             ])
         }}
      end)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "tabs")
      |> assign(
        items: items,
        radio?: radio?,
        zag?: zag?,
        variant: variant,
        segmented?: segmented?,
        part: if(zag?, do: "trigger", else: "segment"),
        hook: rest[:"phx-hook"] || rest["phx-hook"] || "LanternTabs",
        rest: Map.drop(rest, ["role", :role, "phx-hook", :"phx-hook"])
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-tabs-list", @segmented? && "lui-segmented", @class])}
      data-variant={@variant}
      data-size={@size || "md"}
      role={if @radio?, do: "radiogroup", else: "tablist"}
      phx-hook={@hook}
      phx-mounted={@zag? && Shared.ignore_zag_attrs("tabs")}
      data-zag={@zag?}
      data-scope={@zag? && "tabs"}
      data-active-tab={@active_tab}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
      {@rest}
    >
      <%= for {tab, meta} <- @items do %>
        <.link
          :if={meta.link?}
          patch={tab[:patch]}
          navigate={tab[:navigate]}
          href={tab[:href]}
          class={meta.class}
          data-scope={@zag? && "tabs"}
          data-part={@part}
          data-value={tab[:name]}
          role={if @radio?, do: "radio", else: "tab"}
          aria-checked={@radio? && to_string(meta.active?)}
          tabindex={meta.tabindex}
          aria-selected={unless @radio?, do: to_string(meta.active?)}
        >
          {render_slot(tab)}
        </.link>
        <button
          :if={!meta.link?}
          type="button"
          class={meta.class}
          data-scope={@zag? && "tabs"}
          data-part={@part}
          data-value={tab[:name]}
          role={if @radio?, do: "radio", else: "tab"}
          aria-checked={@radio? && to_string(meta.active?)}
          disabled={tab[:disabled]}
          data-disabled-item={tab[:disabled]}
          tabindex={meta.tabindex}
          phx-click={tab[:"phx-click"]}
          phx-value-tab={tab[:"phx-value-tab"] || unless(tab[:"phx-value-segment"], do: tab[:name])}
          phx-value-segment={tab[:"phx-value-segment"]}
          phx-target={tab[:"phx-target"]}
          aria-selected={unless @radio?, do: to_string(meta.active?)}
        >
          {render_slot(tab)}
        </button>
      <% end %>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  The content of one tab. It is in the page only while `active`.

      <.tabs_panel name="files" active={@tab == "files"}>report.pdf</.tabs_panel>
  """
  attr(:name, :string, required: true, doc: "`name` of the tab it belongs to.")
  attr(:active, :boolean, default: false, doc: "When true, the panel is rendered.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the panel.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Panel content.")

  def tabs_panel(assigns) do
    ~H"""
    <div
      :if={@active}
      class={Class.merge(["lui-tabs-panel", @class])}
      role="tabpanel"
      data-tab={@name}
      data-scope="tabs"
      data-part="content"
      data-value={@name}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  defp radiogroup?(rest), do: (rest[:role] || rest["role"]) == "radiogroup"
end
