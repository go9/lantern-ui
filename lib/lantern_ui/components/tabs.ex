defmodule LanternUI.Components.Tabs do
  @moduledoc """
  Tabs — segmented tab list + panels. Server-driven: the active tab is an assign, tabs emit
  `phx-click` (or `patch`/`navigate`) and panels render with `active`.

      <.tabs id="orders-tabs">
        <.tabs_list active_tab={@tab}>
          <:tab name="all" phx-click="set_tab" phx-value-tab="all">
            All <.badge size="sm">{@counts.all}</.badge>
          </:tab>
          <:tab name="pending" phx-click="set_tab" phx-value-tab="pending">Pending</:tab>
        </.tabs_list>
        <.tabs_panel name="all" active={@tab == "all"}>…</.tabs_panel>
        <.tabs_panel name="pending" active={@tab == "pending"}>…</.tabs_panel>
      </.tabs>

      <.tabs_list id="scope" variant="segmented" size="sm" active_tab={@scope} aria-label="View">
        <:tab name="all" patch={~p"/tickets"}>All</:tab>
        <:tab name="active" patch={~p"/tickets?scope=active"}>Active</:tab>
      </.tabs_list>

  When everything is on the page already, leave the server out of it. The browser switches these:

      <.tabs id="install" label="Install with">
        <:panel label="mix.exs">{@mix_exs}</:panel>
        <:panel label="Igniter">mix igniter.install lantern_ui</:panel>
      </.tabs>

  Tabs that people open and close get an `on_close`, with the name of the tab in `"tab"`. The
  cross is for the mouse; on the keyboard it is Delete:

      <.tabs_list id="files" active_tab={@file} aria-label="Open files">
        <:tab :for={file <- @files} name={file} phx-click="show" on_close="close">{file}</:tab>
      </.tabs_list>

  Tabs given `patch`/`navigate`/`href` render as links — the pattern `data_table`
  uses so tab state lives in the URL. A `tabs_list` with an `id` mounts
  `LanternTabs` for arrow-key activation. Pass `role="radiogroup"` when the
  list is a standalone control with no panels.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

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

  attr(:id, :string,
    default: nil,
    doc: "Stable id; required to mount `LanternTabs` for arrow-key activation."
  )

  attr(:active_tab, :string, default: nil, doc: "Name of the currently selected tab.")

  attr(:controlled, :boolean,
    default: false,
    doc: "Strict server-driven value even without `active_tab`."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Server event pushed on selection (`lantern:tabs:set-value` replies)."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Bubbling DOM CustomEvent dispatched on selection."
  )

  attr(:variant, :string,
    default: "segmented",
    values: ~w(segmented underline),
    doc: "segmented is pill-style; underline is text tabs."
  )

  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "Tab control density.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot :tab,
    required: true,
    doc: "One tab trigger; link via patch/navigate/href or button via phx-click." do
    attr(:name, :string, doc: "Stable tab key; matched against active_tab.")
    attr(:patch, :string, doc: "LiveView patch URL; renders the tab as a link.")
    attr(:navigate, :string, doc: "LiveView navigate URL; renders the tab as a link.")
    attr(:href, :any, doc: "External/full-page href; renders the tab as a link.")
    attr(:disabled, :boolean, doc: "Disable this trigger.")
    attr(:class, :any, doc: "Extra classes on this tab trigger.")
    attr(:"phx-click", :string, doc: "LiveView click event when not using patch/navigate.")
    attr(:"phx-value-tab", :string, doc: "phx-value-tab payload; defaults to name.")

    attr(:"phx-value-segment", :string,
      doc: "Legacy segmented alias payload; sent as params[\"segment\"]."
    )

    attr(:"phx-target", :any, doc: "LiveView target for the click event.")

    attr(:on_close, :any,
      doc: "Event that closes the tab. Adds a cross, and Delete on the keyboard. Needs an `id`."
    )
  end

  slot(:inner_block, doc: "Optional extra content inside the tab list.")

  def tabs_list(assigns) do
    rest = assigns.rest
    radio? = radiogroup?(rest)
    segmented? = assigns.variant == "segmented"
    roving? = segmented? and is_binary(assigns.id)
    has_current? = not is_nil(assigns.active_tab)

    hooked? = is_binary(assigns.id)
    # Zag owns hooked tablists; radiogroup lists stay on the legacy
    # keyboard path (Zag's tab machine queries role=tab).
    zag? = hooked? and not radio?

    hook =
      Map.get(rest, "phx-hook") ||
        Map.get(rest, :"phx-hook") ||
        if(hooked?, do: "LanternTabs")

    items =
      assigns.tab
      |> Enum.with_index()
      |> Enum.map(fn {tab, index} ->
        active? = tab[:name] == assigns.active_tab

        {tab,
         %{
           active?: active?,
           link?: tab[:patch] || tab[:navigate] || tab[:href],
           tabindex: if(roving?, do: tab_index(active?, index, has_current?)),
           class:
             Class.merge([
               "lui-tab",
               segmented? && "lui-segmented-item",
               active? && "lui-tab-active",
               segmented? && active? && "lui-segmented-item-active",
               tab[:class]
             ]),
           part:
             cond do
               not hooked? -> nil
               zag? -> "trigger"
               segmented? -> "segment"
               true -> "tab"
             end,
           value: if(hooked?, do: tab[:name])
         }}
      end)

    assigns =
      assign(assigns,
        items: items,
        radio?: radio?,
        segmented?: segmented?,
        hook: hook,
        zag?: zag?,
        list_role: if(radio?, do: "radiogroup", else: "tablist"),
        rest: Map.drop(rest, ["role", :role, "phx-hook", :"phx-hook"])
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-tabs-list", @segmented? && "lui-segmented", @class])}
      data-variant={@variant}
      data-size={@size}
      role={@list_role}
      phx-hook={@hook}
      phx-mounted={@zag? && Shared.ignore_zag_attrs("tabs")}
      data-zag={@zag? || nil}
      data-scope={@zag? && "tabs"}
      data-active-tab={@active_tab}
      data-controlled={@controlled || nil}
      data-value={if @controlled, do: @active_tab || ""}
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
      data-part={@meta.part}
      data-value={@meta.value}
      role={if @radio?, do: "radio", else: "tab"}
      aria-checked={@radio? && to_string(@meta.active?)}
      aria-disabled={@tab[:disabled] && "true"}
      aria-selected={unless @radio?, do: to_string(@meta.active?)}
      aria-keyshortcuts={@tab[:on_close] && "Delete"}
      tabindex={@meta.tabindex}
    >
      {render_slot(@tab)}
    </.link>
    <button
      :if={!@meta.link?}
      type="button"
      class={@meta.class}
      data-scope={@zag? && "tabs"}
      data-part={@meta.part}
      data-value={@meta.value}
      role={if @radio?, do: "radio", else: "tab"}
      aria-checked={@radio? && to_string(@meta.active?)}
      disabled={@tab[:disabled]}
      data-disabled-item={@tab[:disabled] || nil}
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

  attr(:name, :string, required: true, doc: "Tab key this panel belongs to.")
  attr(:active, :boolean, default: false, doc: "When true, the panel is rendered.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Panel body content.")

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

  defp radiogroup?(rest) when is_map(rest) do
    Map.get(rest, "role") == "radiogroup" or Map.get(rest, :role) == "radiogroup"
  end

  defp radiogroup?(_), do: false

  defp tab_index(true, _index, _has_current?), do: "0"
  defp tab_index(_active?, 0, false), do: "0"
  defp tab_index(_active?, _index, _has_current?), do: "-1"
end
