defmodule LanternUI.GeneratedIdTest do
  # A component called without an `id` generates one. A patch must not replace
  # it: LiveView would then swap the element and its hook state would be lost.
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI
    use LanternUI.Agent

    def mount(_params, _session, socket), do: {:ok, assign(socket, :tick, 0)}
    def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}

    def render(assigns) do
      ~H"""
      <button phx-click="tick">Tick</button>
      <section data-case="tooltip">
        <.tooltip value={"Tip #{@tick}"}>T {@tick}</.tooltip>
      </section>
      <section data-case="popover">
        <.popover open={@tick > 0}>
          P<:content>{@tick}</:content>
        </.popover>
      </section>
      <section data-case="dropdown">
        <.dropdown label={"D #{@tick}"}><.dropdown_button>{@tick}</.dropdown_button></.dropdown>
      </section>
      <section data-case="menu">
        <.menu label={"M #{@tick}"}>
          <.menu_item>{@tick}</.menu_item>
        </.menu>
      </section>
      <section data-case="menubar">
        <.menubar label={"B #{@tick}"}>
          <.menubar_menu label={"F #{@tick}"}>
            <.menu_item>{@tick}</.menu_item>
          </.menubar_menu>
        </.menubar>
      </section>
      <section data-case="alert">
        <.alert title={"A #{@tick}"}>{@tick}</.alert>
      </section>
      <section data-case="switch"><.switch label={"S #{@tick}"} checked={@tick > 0} /></section>
      <section data-case="radio">
        <.radio label={"R #{@tick}"}><:radio value="a" label={"A #{@tick}"} /></.radio>
      </section>
      <section data-case="native select">
        <.select native options={["a", "b"]} label={"N #{@tick}"} />
      </section>
      <section data-case="accordion">
        <.accordion class={"c-#{@tick}"}>
          <.accordion_item expanded={@tick > 0}>
            <:header>{@tick}</:header><:panel>{@tick}</:panel>
          </.accordion_item>
        </.accordion>
      </section>
      <section data-case="command">
        <.command id="command" label={"C #{@tick}"}>
          <.command_group label={"G #{@tick}"}>
            <.command_item value={@tick}>{@tick}</.command_item>
          </.command_group>
        </.command>
      </section>
      <section data-case="stat">
        <.stat_grid>
          <:stat label={"S #{@tick}"} value={@tick} sparkline_series={[1, 2, @tick]} />
        </.stat_grid>
      </section>
      <section data-case="breadcrumb">
        <.breadcrumb_bar>
          {@tick}
          <:actions :for={n <- 1..5} label={"Action #{n} #{@tick}"}>{n}</:actions>
        </.breadcrumb_bar>
      </section>
      <section data-case="loading_state"><.loading_state label={"L #{@tick}"} /></section>
      <section data-case="thinking">
        <.thinking label={"T #{@tick}"}>
          <:step>{@tick}</:step>
        </.thinking>
        <.thinking label={"T #{@tick}"}>
          <:step>{@tick}</:step>
        </.thinking>
      </section>
      <section data-case="task_row">
        <.task_row :for={_ <- 1..2} state={if rem(@tick, 2) == 0, do: "running", else: "todo"}>
          {@tick}
          <:step>{@tick}</:step>
        </.task_row>
      </section>
      <section data-case="task_plan">
        <.task_plan :for={_ <- 1..2} title={"P #{@tick}"} on_edit="edit">
          <:step doing={"D #{@tick}"}>{@tick}</:step>
        </.task_plan>
      </section>
      <section data-case="tool_chips">
        <.tool_chips :for={_ <- 1..2} label={"R #{@tick}"}>
          <:tool label="Edit" output={"+#{@tick}"} />
          <:file name="a.ex" diff={"+#{@tick}"} />
        </.tool_chips>
      </section>
      <section data-case="agent_screen">
        <.agent_screen :for={_ <- 1..2} name={"A #{@tick}"} />
      </section>
      <section data-case="agent_avatar">
        <.agent_avatar :for={_ <- 1..2} name={"A #{@tick}"} />
      </section>
      """
    end
  end

  @endpoint LanternUI.TestEndpoint
  @moduletag :capture_log
  @idrefs ~w(id for data-input-id aria-controls aria-labelledby aria-describedby)

  test "generated ids survive patches, and references keep pointing at them" do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    before = ids(html)
    view |> element("button", "Tick") |> render_click()
    now = view |> render_click("tick") |> ids()
    assert for({name, ids} <- now, ids != before[name], do: name) == []

    for name <- ~w(thinking task_row task_plan tool_chips agent_screen agent_avatar) do
      [{"id", ids} | _] = now[name]
      assert Enum.uniq(ids) == ids, name
    end
  end

  defp ids(html) do
    for section <- html |> Floki.parse_document!() |> Floki.find("[data-case]"), into: %{} do
      [name] = Floki.attribute(section, "data-case")
      {name, for(attr <- @idrefs, do: {attr, Floki.attribute(section, "[#{attr}]", attr)})}
    end
  end
end
