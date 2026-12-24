defmodule LanternUI.QA.BoardComponent do
  @moduledoc false
  # Two lists whose drops go to this component: the LiveView around it ignores the event.
  use Phoenix.LiveComponent
  use LanternUI

  def mount(socket), do: {:ok, assign(socket, next: ["one", "two"], done: [])}

  def handle_event("move", %{"ids" => ids, "to" => "done"}, socket) do
    {:noreply, assign(socket, next: socket.assigns.next -- ids, done: socket.assigns.done ++ ids)}
  end

  def render(assigns) do
    ~H"""
    <div id={@id}>
      <.sortable
        :for={{key, cards} <- [next: @next, done: @done]}
        id={"#{@id}-#{key}"}
        key={to_string(key)}
        group={@id}
        aria-label={to_string(key)}
        on_drop="move"
        phx-target={@myself}
      >
        <div
          :for={card <- cards}
          id={"card-#{card}"}
          data-part="item"
          data-id={card}
          draggable="true"
          tabindex="0"
        >
          {card}
        </div>
      </.sortable>
      <output id={"#{@id}-order"}>{Enum.join(@next, ",")} | {Enum.join(@done, ",")}</output>
    </div>
    """
  end
end

defmodule LanternUI.QA.FoundationLive do
  @moduledoc false
  # Host page for foundation.mjs: shared hook behaviour that only a real browser shows.
  use Phoenix.LiveView
  use LanternUI

  @options [{"Active", "active"}, {"Archived", "archived"}]

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       options: @options,
       submitted: nil,
       controlled: [],
       accept: true,
       tick: 0,
       form: %{},
       results: ["Alpha", "Beta"],
       other?: false,
       chats: 8,
       chat: "8"
     )}
  end

  def handle_event("submit", params, socket),
    do: {:noreply, assign(socket, :submitted, params |> Map.delete("_target") |> inspect())}

  def handle_event("controlled", %{"value" => value}, socket),
    do:
      {:noreply, if(socket.assigns.accept, do: assign(socket, :controlled, value), else: socket)}

  def handle_event("chat", %{"tab" => tab}, socket), do: {:noreply, assign(socket, :chat, tab)}

  def handle_event("chats", %{"count" => count}, socket),
    do: {:noreply, assign(socket, :chats, String.to_integer(count))}

  def handle_event("change", params, socket), do: {:noreply, assign(socket, :form, params)}

  def handle_event("command_search", %{"query" => query}, socket),
    do:
      {:noreply,
       assign(socket, :results, Enum.filter(["Alpha", "Beta"], &(&1 =~ String.capitalize(query))))}

  def handle_event("command_select", %{"value" => value}, socket),
    do: {:noreply, assign(socket, :submitted, value)}

  def handle_event("refuse", _params, socket), do: {:noreply, assign(socket, :accept, false)}
  def handle_event("other", _params, socket), do: {:noreply, assign(socket, :other?, true)}
  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <button id="tick" phx-click="tick">Patch {@tick}</button>
    <output id="submitted">{@submitted}</output>

    <form id="live-form" phx-submit="submit">
      <.select id="one" name="one" options={@options} placeholder="Pick" />
      <.select id="many" name="many" options={@options} placeholder="Pick" multiple />
      <button type="submit">Submit</button>
    </form>
    <form id="change-form" phx-change="change">
      <.slider id="c-slider" name="slider" value={@form["slider"] || 20} label="Volume" />
      <.radio id="c-radio" name="radio" value={@form["radio"] || "a"}>
        <:radio value="a" label="A" /><:radio value="b" label="B" />
      </.radio>
      <.switch id="c-switch" name="switch" value={@form["switch"]} label="Switch" />
      <.checkbox id="c-checkbox" name="checkbox" value={@form["checkbox"]} label="Checkbox" />
      <.select
        id="c-select"
        name="select"
        options={@options}
        value={@form["select"]}
        placeholder="Pick"
      />
      <.select
        id="c-search"
        name="search"
        options={@options}
        value={@form["search"]}
        searchable
        placeholder="Pick"
      />
      <.autocomplete
        id="c-who"
        name="who"
        options={@options}
        value={@form["who"]}
        label="Who"
      />
      <.date_picker id="c-date" name="date" value={@form["date"] || "2026-12-22"} label="Day" />
    </form>
    <form id="plain-form">
      <.select id="plain" name="plain" options={@options} placeholder="Pick" />
    </form>
    <.select
      id="controlled"
      name="controlled"
      options={@options}
      value={@controlled}
      placeholder="Pick"
      on_change="controlled"
      controlled
    />
    <.dropdown id="dropdown" label="Dropdown">
      <.dropdown_button>First {@tick}</.dropdown_button>
    </.dropdown>
    <.dropdown id="own-ids" label="Own ids">
      <.dropdown_button id="item-a">Apple</.dropdown_button>
      <.dropdown_button id="item-b">Banana</.dropdown_button>
      <.dropdown_button id="item-c">Cherry {@tick}</.dropdown_button>
      <.dropdown_link id="item-d" href="#date">Date</.dropdown_link>
    </.dropdown>
    <form id="trigger-form" phx-submit="submit">
      <.dropdown id="form-dropdown">
        <:toggle><.button>Dropdown {@tick}</.button></:toggle>
        <.dropdown_button>First</.dropdown_button>
      </.dropdown>
      <.popover id="form-popover">
        <.button>Popover {@tick}</.button>
        <:content>Panel</:content>
      </.popover>
    </form>
    <.modal id="modal">
      <p>Modal</p>
    </.modal>
    <.alert_dialog id="alert">
      <:title>Delete this project?</:title>
      <:description>This removes the project and every file in it. You cannot undo it.</:description>
      <:cancel><.button>Cancel</.button></:cancel>
      <:action><.button color="danger">Delete</.button></:action>
    </.alert_dialog>
    <.command id="command" label="Command">
      <.command_item value="a">A</.command_item>
      <.select id="in-command" name="in_command" options={@options} placeholder="Pick" />
    </.command>
    <.command id="palette" label="Palette" hotkey={nil}>
      <.command_item :for={name <- @results} id={"result-#{name}"} value={name}>{name}</.command_item>
    </.command>
    <div id="legacy" phx-hook="LanternModal" data-close-on-esc="true" hidden>
      <div data-part="panel"><button data-part="close">Legacy</button></div>
    </div>
    <.modal id="layers">
      <.date_picker id="in-modal-date" name="in_modal_date" label="Date" />
      <.autocomplete id="in-modal-who" name="in_modal_who" options={@options} label="Who" />
      <.select id="in-modal-search" name="s" options={@options} searchable placeholder="Search" />
      <.select id="in-modal-select" name="t" options={@options} placeholder="Pick" />
    </.modal>
    <.date_picker
      id="date"
      name="date"
      label={"Date #{@tick}"}
      value={if @tick > 0, do: "2026-12-22"}
    />
    <.menubar id="bar" label={"Bar #{@tick}"}>
      <.menubar_menu id="file" label="File">
        <.menu_item>New {@tick}</.menu_item>
        <.menu_item>Open</.menu_item>
      </.menubar_menu>
    </.menubar>
    <.sheet id="sheet" title="Sheet">
      <.date_picker id="in-sheet-date" name="in_sheet_date" label="Date" />
    </.sheet>
    <.button id="solid" variant="solid">Save</.button>
    <.button id="pressed-other" pressed><.icon name="funnel" /></.button>
    <.button id="pressed-bookmark" pressed><.icon name="bookmark" /></.button>
    <button id="other" phx-click="other">Server changes every value</button>
    <.radio id="radio" name="radio" value={if @other?, do: "b", else: "a"}>
      <:radio value="a" label="A" />
      <:radio value="b" label={"B #{@tick}"} />
    </.radio>
    <.slider id="slider" name="slider" value={if @other?, do: 70, else: 20} />
    <.slider id="free-slider" name="free" value={20} label={"Free #{@tick}"} />
    <div id="chats-box">
      <.tabs_list id="chats" size="sm" active_tab={@chat} aria-label="Open chats">
        <:tab :for={n <- 1..@chats} name={to_string(n)} phx-click="chat" on_close="close">
          <span>{n}. A chat with a long name</span>
        </:tab>
      </.tabs_list>
    </div>
    <button :for={n <- [5, 7, 8]} id={"chats-#{n}"} phx-click="chats" phx-value-count={n}>{n}</button>
    <.tabs_list id="tabs" active_tab={if @other?, do: "b", else: "a"} controlled>
      <:tab name="a">A</:tab>
      <:tab name="b">B</:tab>
    </.tabs_list>
    <.accordion id="accordion" value={if @other?, do: ["b"], else: ["a"]} controlled>
      <.accordion_item id="a">
        <:header>A</:header><:panel>Panel A</:panel>
      </.accordion_item>
      <.accordion_item id="b">
        <:header>B</:header><:panel>Panel B</:panel>
      </.accordion_item>
    </.accordion>
    <.popover class={"no-id-#{@tick}"}>
      <button id="no-id-trigger">No id</button>
      <:content>
        <p id="no-id-content">Patched {@tick} times</p>
      </:content>
    </.popover>
    <.accordion id="growing">
      <.accordion_item :if={@tick > 0} id="late">
        <:header>Late {@tick}</:header>
        <:panel>Late panel</:panel>
      </.accordion_item>
    </.accordion>
    <.pagination
      id="pager"
      meta={%{current_page: if(@other?, do: 3, else: 1), total_pages: 5}}
      patch_fn={fn _ -> "/foundation" end}
    />
    <.tree :let={t} id="tree" label="Tree"><.tree_item tree={t} id="tree-a" label="A" /></.tree>
    <div id="outsider" data-part="item" aria-selected={to_string(@other?)}>Not in the tree</div>
    <.button id="solid-success" variant="solid" color="success">Success</.button>
    <.button id="solid-warning" variant="solid" color="warning">Warning</.button>
    <.badge
      :for={color <- ~w(neutral primary accent info success warning promo)}
      id={"badge-#{color}"}
      variant="solid"
      color={color}
    >
      {color}
    </.badge>
    <div id="lines" style="width: 760px">
      <.time_series_chart
        id="line-chart"
        aria_label="Two series"
        series={
          for {label, from} <- [{"Early", 0}, {"Late", 6}] do
            %{
              label: label,
              points:
                for(
                  h <- from..(from + 6),
                  do: %{x: DateTime.add(~U[2026-12-22 00:00:00Z], h, :hour), y: h}
                )
            }
          end
        }
      />
    </div>
    <div id="long-chart" style="overflow: auto; position: relative">
      <.time_series_chart
        id="long"
        aria_label="Long"
        series={[%{id: "a", label: "A", points: for(n <- 1..60, do: %{x: "Day #{n}", y: n})}]}
      />
    </div>
    <.live_component module={LanternUI.QA.BoardComponent} id="board" />
    <button id="refuse" phx-click="refuse">Refuse changes</button>
    """
  end
end
