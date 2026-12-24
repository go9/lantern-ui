defmodule LanternUI.QA.PatchLive do
  @moduledoc false
  # Host page for patch.mjs: every component shows `tick`, so each patch reaches all of them.
  # A reconnect mounts again, with a new `mount` id and none of the state.
  # With `?late` they come while LiveView has their parent locked: its hook has pushed an event,
  # and the answer waits behind the patch that brings them.
  use Phoenix.LiveView
  use LanternUI
  use LanternUI.Agent

  @options [{"Active", "active"}, {"Archived", "archived"}, {"Deleted", "deleted"}]

  @meta %{
    flop: %{page_size: 10, order_by: nil, order_directions: nil},
    params: %{},
    current_page: 1,
    total_pages: 1,
    page_size: 10,
    total_count: 3
  }

  def mount(params, _session, socket) do
    mount = System.unique_integer([:positive])
    late? = is_map_key(params, "late")

    if late? and connected?(socket) do
      send(self(), :wait)
      send(self(), :show)
    end

    {:ok, assign(socket, tick: 0, mount: mount, options: @options, meta: @meta, show: !late?)}
  end

  def handle_info(:wait, socket) do
    Process.sleep(700)
    {:noreply, socket}
  end

  def handle_info(:show, socket), do: {:noreply, assign(socket, :show, true)}

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <button id="tick" phx-click="tick">Patch {@tick}</button>
    <output id="mount">{@mount}</output>
    <%!-- Away from the edge: there the scrollbar of Safari takes the click. --%>
    <div id="parent" phx-hook="QaLock" style="padding: 0 20px">
      {if @show, do: components(assigns)}
    </div>
    """
  end

  defp components(assigns) do
    ~H"""
    <.select id="select" name="select" options={@options} label={"Select #{@tick}"} />
    <.autocomplete id="autocomplete" name="who" options={@options} label={"Who #{@tick}"} />
    <.date_picker id="date" name="date" label={"Date #{@tick}"} />
    <.dropdown id="dropdown" label="Dropdown">
      <.dropdown_button>First {@tick}</.dropdown_button>
      <.dropdown_button>Second</.dropdown_button>
    </.dropdown>
    <.popover id="popover">
      <button id="popover-button">Popover</button>
      <:content>Patched {@tick} <input id="popover-input" aria-label="Popover text" /></:content>
    </.popover>
    <.tooltip id="tooltip" value={"Tip #{@tick}"}>
      <button id="tooltip-button">Tooltip</button>
    </.tooltip>
    <.accordion id="accordion">
      <.accordion_item id="one">
        <:header>One</:header><:panel>1 {@tick}</:panel>
      </.accordion_item>
      <.accordion_item id="two">
        <:header>Two</:header><:panel>2 {@tick}</:panel>
      </.accordion_item>
    </.accordion>
    <.collapsible id="collapsible">
      <:header>Section {@tick}</:header>
      <input id="collapsible-input" aria-label="Section text" />
    </.collapsible>
    <.tabs id="tabs-root">
      <.tabs_list id="tabs" aria-label={"Tabs #{@tick}"}>
        <:tab name="a">A</:tab>
        <:tab name="b">B</:tab>
      </.tabs_list>
    </.tabs>
    <.modal id="modal">
      Patched {@tick} <input id="modal-input" aria-label="Modal text" />
    </.modal>
    <.sheet id="sheet" title="Sheet">
      Patched {@tick} <input id="sheet-input" aria-label="Sheet text" />
    </.sheet>
    <.alert_dialog id="alert">
      <:title>Delete {@tick}?</:title>
      <:description>You cannot undo this.</:description>
      <:cancel><.button id="alert-cancel">Cancel</.button></:cancel>
      <:actions><.button id="alert-delete" color="danger">Delete</.button></:actions>
    </.alert_dialog>
    <.command id="command" label={"Command #{@tick}"} hotkey={nil}>
      <.command_item id="command-one" value="one">One</.command_item>
      <.command_item id="command-two" value="two">Two</.command_item>
    </.command>
    <.thinking id="thinking" state="done" label={"Thought #{@tick}"}>
      <:step on_click="look">Step {@tick}</:step>
    </.thinking>
    <.data_table
      id="table"
      rows={@options}
      row_id={&elem(&1, 1)}
      meta={@meta}
      path="/patch"
      column_settings
    >
      <:filter field={:name} type={:text} label="Name" />
      <:filter field={:state} type={:text} label="State" />
      <:col :let={{name, _}} label="Name">{name} {@tick}</:col>
      <:col :let={{_, state}} label="State">{state}</:col>
    </.data_table>
    <%!-- These also get another state with the patch. --%>
    <.task_rows>
      <.task_row id="task" state={if @tick == 0, do: "running", else: "done"} rank={1}>
        Task
        <:step>Step {@tick}</:step>
      </.task_row>
    </.task_rows>
    <.task_plan
      id="plan"
      title="Plan"
      state={if @tick == 0, do: "running", else: "waiting"}
      on_stop="stop"
      on_approve="approve"
    >
      <:step id="one" state={if @tick == 0, do: "running", else: "waiting"} ask="Go on?">One</:step>
    </.task_plan>
    <.tool_chips id="tools" label={"Run #{@tick}"} finished_at={if @tick > 0, do: DateTime.utc_now()}>
      <:tool label="Read" output={"line #{@tick}"} />
    </.tool_chips>
    <.agent_screen id="screen" name="Agent" recording_since={if @tick > 0, do: DateTime.utc_now()}>
      <:actions><button id="screen-action">Patched {@tick}</button></:actions>
    </.agent_screen>
    <.sent_message id="sent" text="Cones?" on_edit="look" data-tick={@tick} />
    <.streaming_text id="answer" copy_text={"#{@tick}"}>
      Answer {@tick}
      <:source title={"Page #{@tick}"} href="https://example.com" />
    </.streaming_text>
    <.streaming_text id="stream" streaming>
      <p>Read this. {String.duplicate("More words. ", 40 + @tick * 20)}</p>
      <details>
        <summary>Steps</summary><span>Step {@tick}</span>
      </details>
    </.streaming_text>
    <.recommendation_card id="card" title={"Order #{@tick}?"} on_select="look">
      <:option value="a" title="A">A</:option>
      <:option value="b" title="B">B {@tick}</:option>
    </.recommendation_card>
    <.selection_actions id="passage" on_action="look">
      <p id="passage-text" phx-no-format>Number {@tick} One two three</p>
      <:action name="explain">Explain {@tick}</:action>
      <:action name="shorten" more>Shorten</:action>
    </.selection_actions>
    <.carousel id="carousel" label="Quotes" min="100%" autoplay={60}>
      <:item>One {@tick}</:item>
      <:item>Two</:item>
      <:item>Three</:item>
    </.carousel>
    """
  end
end
