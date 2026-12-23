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
  alias LanternUI.Components.Icon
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

  When everything is on the page already, leave the server out of it. The browser switches these:

      <.tabs id="install" label="Install with">
        <:panel label="mix.exs">{@mix_exs}</:panel>
        <:panel label="Igniter">mix igniter.install lantern_ui</:panel>
      </.tabs>
  """
  attr(:id, :string, default: nil, doc: "Element id for the tabs root. Needed with `panel`.")
  attr(:label, :string, default: nil, doc: "Name of the list of tabs, with `panel`.")

  attr(:variant, :string,
    default: "segmented",
    values: ~w(segmented underline),
    doc: "Look of the list of tabs, with `panel`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot :panel, doc: "A tab and its panel, both on the page. The browser switches them." do
    attr(:label, :string, required: true, doc: "Text of the tab.")
  end

  slot(:inner_block, doc: "tabs_list and tabs_panel children, when the server switches them.")

  def tabs(%{panel: [_ | _], id: nil}),
    do: raise(ArgumentError, ~s(<.tabs> with a :panel needs an id))

  def tabs(%{panel: [_ | _]} = assigns) do
    assigns =
      assigns
      |> assign(:panels, Enum.with_index(assigns.panel))
      |> assign(:list, "#{assigns.id}-list")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-tabs", @class])}
      phx-mounted={Shared.ignore_zag_attrs("tabs")}
      {@rest}
    >
      <div
        id={@list}
        class={["lui-tabs-list", @variant != "underline" && "lui-segmented"]}
        data-variant={@variant || "segmented"}
        data-size="md"
        role="tablist"
        aria-label={@label}
        phx-hook="LanternTabs"
        data-zag
        data-scope="tabs"
        data-default-value="0"
      >
        <button
          :for={{panel, i} <- @panels}
          type="button"
          id={"tabs:#{@list}:trigger-#{i}"}
          class={[
            "lui-tab",
            @variant != "underline" && "lui-segmented-item",
            i == 0 && "lui-tab-active",
            i == 0 && @variant != "underline" && "lui-segmented-item-active"
          ]}
          data-scope="tabs"
          data-part="trigger"
          data-value={i}
          role="tab"
          aria-selected={to_string(i == 0)}
          aria-controls={"tabs:#{@list}:content-#{i}"}
          tabindex={if i == 0, do: "0", else: "-1"}
        >
          {panel.label}
        </button>
      </div>
      <div
        :for={{panel, i} <- @panels}
        id={"tabs:#{@list}:content-#{i}"}
        class="lui-tabs-panel"
        data-scope="tabs"
        data-part="content"
        data-value={i}
        role="tabpanel"
        aria-labelledby={"tabs:#{@list}:trigger-#{i}"}
        tabindex="0"
        hidden={i > 0}
      >
        {render_slot(panel)}
      </div>
    </div>
    """
  end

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

  Tabs that people open and close get an `on_close`, with the name of the tab in `"tab"`. The
  cross is for the mouse and the finger; on the keyboard it is Delete. A screen reader on a phone
  has neither, so also put a way to close it in the panel:

      <.tabs_list active_tab={@file} aria-label="Open files">
        <:tab :for={file <- @files} name={file} phx-click="show" on_close="close">{file}</:tab>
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

    attr(:on_close, :any,
      doc: "Event that closes the tab. Adds a cross, and Delete on the keyboard."
    )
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
      phx-mounted={Shared.ignore_zag_attrs("tabs")}
      data-zag={@zag?}
      data-scope={@zag? && "tabs"}
      data-active-tab={@active_tab}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
      {@rest}
    >
      <%= for {tab, meta} <- @items do %>
        {if !tab[:on_close], do: trigger(assign(assigns, tab: tab, meta: meta))}
        <span :if={tab[:on_close]} class="lui-tab-closable" role="presentation">
          {trigger(assign(assigns, tab: tab, meta: meta))}
          <button
            type="button"
            class="lui-tab-close"
            tabindex="-1"
            aria-hidden="true"
            phx-click={tab[:on_close]}
            phx-value-tab={tab[:name]}
            phx-target={tab[:"phx-target"]}
          >
            <Icon.icon name="x-mark" />
          </button>
        </span>
      <% end %>
      {render_slot(@inner_block)}
    </div>
    """
  end

  defp trigger(assigns) do
    ~H"""
    <.link
      :if={@meta.link?}
      patch={@tab[:patch]}
      navigate={@tab[:navigate]}
      href={@tab[:href]}
      class={@meta.class}
      data-scope={@zag? && "tabs"}
      data-part={@part}
      data-value={@tab[:name]}
      role={if @radio?, do: "radio", else: "tab"}
      aria-checked={@radio? && to_string(@meta.active?)}
      tabindex={@meta.tabindex}
      aria-selected={unless @radio?, do: to_string(@meta.active?)}
      aria-keyshortcuts={@tab[:on_close] && "Delete"}
    >
      {render_slot(@tab)}
    </.link>
    <button
      :if={!@meta.link?}
      type="button"
      class={@meta.class}
      data-scope={@zag? && "tabs"}
      data-part={@part}
      data-value={@tab[:name]}
      role={if @radio?, do: "radio", else: "tab"}
      aria-checked={@radio? && to_string(@meta.active?)}
      disabled={@tab[:disabled]}
      data-disabled-item={@tab[:disabled]}
      tabindex={@meta.tabindex}
      phx-click={@tab[:"phx-click"]}
      phx-value-tab={@tab[:"phx-value-tab"] || unless(@tab[:"phx-value-segment"], do: @tab[:name])}
      phx-value-segment={@tab[:"phx-value-segment"]}
      phx-target={@tab[:"phx-target"]}
      aria-selected={unless @radio?, do: to_string(@meta.active?)}
      aria-keyshortcuts={@tab[:on_close] && "Delete"}
    >
      {render_slot(@tab)}
    </button>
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
