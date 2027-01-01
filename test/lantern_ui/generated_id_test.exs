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
      <section data-case="menubar">
        <.menubar label={"B #{@tick}"}>
          <.menubar_menu label={"F #{@tick}"}>
            <.menu_item>{@tick}</.menu_item>
          </.menubar_menu>
        </.menubar>
      </section>
      <section data-case="alert">
        <.alert title={"A #{@tick}"}>{@tick}</.alert>
        <.alert title="Twin" closable />
      </section>
      <section data-case="choices">
        <.choices name="plan" options={["O #{@tick}"]} other={"E #{@tick}"} />
      </section>
      <section data-case="switch"><.switch label={"S #{@tick}"} checked={@tick > 0} /></section>
      <section data-case="radio">
        <.radio label={"R #{@tick}"}><:radio value="a" label={"A #{@tick}"} /></.radio>
      </section>
      <section data-case="native select">
        <.select native options={["a", "b"]} label={"N #{@tick}"} />
      </section>
      <section data-case="select">
        <.select options={["a", "b"]} label={"L #{@tick}"} />
        <.select options={["a", "b"]} label={"M #{@tick}"} searchable />
      </section>
      <section data-case="autocomplete">
        <.autocomplete options={["a", "b"]} label={"L #{@tick}"} />
        <.autocomplete options={["a", "b"]} label={"M #{@tick}"} />
      </section>
      <section data-case="chat list">
        <.chat_list on_search="tick"><.chat_item label={"C #{@tick}"} navigate="/c" /></.chat_list>
        <.chat_list on_search="tick"><.chat_item label={"D #{@tick}"} navigate="/d" /></.chat_list>
      </section>
      <section data-case="save button">
        <.button saved={@tick > 0}>S {@tick}</.button>
        <.button saved={false}>Twin</.button>
        <.button saved={@tick > 0} disabled={@tick > 0} disabled_reason="All is saved">Off</.button>
      </section>
      <section data-case="carousel">
        <.carousel :for={n <- 1..2} label={"C#{n} #{@tick}"}>
          <:item>I {@tick}</:item>
        </.carousel>
      </section>
      <section data-case="gallery">
        <.gallery :for={n <- 1..2} label={"G#{n} #{@tick}"}>
          <:image src="/a.png" alt="A">I {@tick}</:image>
        </.gallery>
      </section>
      <section data-case="picture_wall">
        <.picture_wall :for={_ <- 1..2} images={["/a.png?#{@tick}"]} rows={1} />
      </section>
      <section data-case="tilt">
        <.tilt :for={n <- 1..2}>T {n} {@tick}</.tilt>
      </section>
      <section data-case="toc">
        <.toc label={"H #{@tick}"}>
          <:item for="a">A {@tick}</:item><h2 id="a">A</h2>
        </.toc>
        <.toc>
          <:item for="b">B</:item><h2 id="b">B</h2>
        </.toc>
      </section>
      <section data-case="accordion">
        <.accordion class={"c-#{@tick}"}>
          <.accordion_item open={@tick > 0}>
            <:header>{@tick}</:header><:panel>{@tick}</:panel>
          </.accordion_item>
        </.accordion>
        <.accordion>
          <.accordion_item>
            <:header>H</:header><:panel>{@tick}</:panel>
          </.accordion_item>
        </.accordion>
      </section>
      <section data-case="tabs">
        <.tabs_list :for={n <- ["a", "b"]} active_tab={if @tick > 0, do: n}>
          <:tab name="a">A {@tick}</:tab>
        </.tabs_list>
      </section>
      <section data-case="theme">
        <.theme preset={if @tick > 0, do: "shadcn"} />
        <.theme />
      </section>
      <section data-case="chart">
        <.chart_card title={"C #{@tick}"}>
          <.time_series_chart
            variant="hero"
            aria_label={"C #{@tick}"}
            series={[%{points: [%{x: 1, y: 1}, %{x: 2, y: @tick}]}]}
          />
        </.chart_card>
      </section>
      <section data-case="command">
        <.command id="command" label={"C #{@tick}"}>
          <.command_group label={"G #{@tick}"}>
            <.command_item value={@tick}>{@tick}</.command_item>
          </.command_group>
        </.command>
      </section>
      <section data-case="relative time">
        <.relative_time datetime={~U[2026-12-22 14:03:00Z]} class={"c-#{@tick}"} />
      </section>
      <section data-case="prose code">
        <.prose_code :for={_ <- 1..2} code={"V #{@tick}"} />
      </section>
      <section data-case="diagram">
        <.diagram :for={_ <- 1..2} label={"D #{@tick}"} source={"flowchart LR\n  A --> B#{@tick}"} />
      </section>
      <section data-case="copy button">
        <.copy_button value={"V #{@tick}"} />
        <.copy_field label={"L #{@tick}"} value={"V #{@tick}"} secret />
      </section>
      <section data-case="shortcut"><.shortcut key="c" phx-value-n={@tick} /></section>
      <section data-case="tags input">
        <.filter_bar :for={v <- ["a", "b"]} on_change="x">
          <:filter key="k" label={"F #{@tick}"} options={["a"]} value={@tick > 0 && v} />
        </.filter_bar>
        <.tags_input name="t" label={"T #{@tick}"} value={["#{@tick}"]} />
      </section>
      <section data-case="file upload">
        <.file_upload
          upload={%Phoenix.LiveView.UploadConfig{name: :f, ref: "f-ref"}}
          on_cancel="tick"
          label={"F #{@tick}"}
        />
      </section>
      <section data-case="checkbox">
        <.checkbox name="c" label={"C #{@tick}"} indeterminate={@tick == 0} />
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
        <.breadcrumb_bar>
          <:actions label="Edit">{@tick}</:actions>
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
      <section data-case="prompt_bar">
        <.prompt_bar on_send="tick" placeholder={"P #{@tick}"}>
          <:source name={"S #{@tick}"} />
          <:tools>
            <.model_picker on_change="tick">
              <:model value="a">{@tick}</:model>
            </.model_picker>
          </:tools>
        </.prompt_bar>
        <.prompt_bar on_send="tick" placeholder={"P #{@tick}"}>
          <:source name={"S #{@tick}"} />
          <:tools>
            <.model_picker on_change="tick">
              <:model value="a">{@tick}</:model>
            </.model_picker>
          </:tools>
        </.prompt_bar>
      </section>
      <section data-case="chat">
        <.chat :for={_ <- 1..2} label={"C #{@tick}"}>
          <.chat_message>{@tick}</.chat_message>
        </.chat>
      </section>
      <section data-case="search">
        <.search :for={_ <- 1..2} label={"S #{@tick}"}>
          <:result>{@tick}</:result>
        </.search>
      </section>
      <section data-case="sidebar_nav">
        <.sidebar_nav :for={_ <- 1..2} label={"N #{@tick}"}>
          <:workspace name={"W #{@tick}"}>{@tick}</:workspace>
          <:chat label={"C #{@tick}"} />
        </.sidebar_nav>
      </section>
      <section data-case="agent tables">
        <.diff_table title={"T #{@tick}"} rows={[%{id: 1, change: "added"}]} on_toggle="tick">
          <:col label="A">{@tick}</:col>
        </.diff_table>
        <.filter_table label="F" rows={[%{id: 1, status: "a"}]} on_change="tick">
          <:filter value="a">{@tick}</:filter>
          <:col label="A">{@tick}</:col>
        </.filter_table>
        <.records_table label="R" rows={[%{id: 1, name: "A"}]}>
          <:col label="A" key="a">{@tick}</:col>
          <:menu key="a">{@tick}</:menu>
          <:new_col on_click="tick">{@tick}</:new_col>
        </.records_table>
        <.insight_cards>
          <:card>
            <.insight_chart label={"C #{@tick}"}>
              <:series name="A" values={[1, @tick]} />
            </.insight_chart>
            <.insight_split label={"S #{@tick}"}><:part name="A" percent={@tick} /></.insight_split>
          </:card>
        </.insight_cards>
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
      <section data-case="streaming_text">
        <.sent_message :for={_ <- 1..2} text={"Q #{@tick}"} on_edit="x" />
        <.streaming_text :for={_ <- 1..2} copy_text={"#{@tick}"} streaming={@tick == 0}>
          {@tick}
          <:source title={"S #{@tick}"} href="/s" />
          <:follow_up>{@tick}</:follow_up>
        </.streaming_text>
      </section>
      <section data-case="code_block"><.code_block :for={_ <- 1..2} code={"c #{@tick}"} /></section>
      <section data-case="recommendation_card">
        <.recommendation_card :for={_ <- 1..2} title={"R #{@tick}"} accepted={@tick > 0}>
          <:option value="a" title="A">{@tick}</:option>
          <:option value="b" title="B">{@tick}</:option>
        </.recommendation_card>
      </section>
      <section data-case="automation_sentence">
        <.automation_sentence
          :for={_ <- 1..2}
          title={"A #{@tick}"}
          value={"#{@tick} {a} {b} #{@tick}"}
          on_change="write"
          on_toggle="toggle"
          enabled={if @tick > 0, do: true}
        >
          <:option value="a" label={"a #{@tick}"} kind="trigger" />
          <:option value="b" label="b" kind="action">{@tick}</:option>
        </.automation_sentence>
      </section>
      <section data-case="fine_tune_card">
        <.fine_tune_card title={"F #{@tick}"} on_change="tune">
          <:choice name="layout" label="Layout" value={@tick} options={[0, 1, 2]} />
          <:number name="width" label="Width" value={@tick} />
          <:select name="type" label="Type" value={@tick} options={[0, 1, 2]} />
        </.fine_tune_card>
        <.fine_tune_card title={"F #{@tick}"} on_change="tune" />
      </section>
      <section data-case="selection_actions">
        <.selection_actions :for={_ <- 1..2} on_action="x">
          {@tick}
          <:action name="a">{@tick}</:action>
          <:action name="b" more>{@tick}</:action>
        </.selection_actions>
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
    generated = for {_, attrs} <- before, {"id", ids} <- attrs, id <- ids, do: id
    assert generated == Enum.uniq(generated)
    view |> element("button", "Tick") |> render_click()
    now = view |> render_click("tick") |> ids()
    assert for({name, ids} <- now, ids != before[name], do: name) == []

    all = html |> Floki.parse_document!() |> Floki.attribute("[id]", "id")
    assert all -- Enum.uniq(all) == [], "two instances got the same id"
  end

  test "two of the same without an id get different ones" do
    view = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    again = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    [first, second] = for {:ok, _view, html} <- [view, again], do: ids(html)

    names =
      ~w(tooltip popover dropdown menubar alert chart shortcut checkbox thinking prompt_bar chat search sidebar_nav)

    more = ["relative time", "copy button", "tags input"]

    for name <- names ++ more do
      {"id", ids} = List.keyfind(first[name], "id", 0)
      {"id", others} = List.keyfind(second[name], "id", 0)
      generated = Enum.filter(ids, &(&1 =~ "lui-"))
      assert generated != [], name
      assert generated -- others == generated, name
    end
  end

  defp ids(html) do
    for section <- html |> Floki.parse_document!() |> Floki.find("[data-case]"), into: %{} do
      [name] = Floki.attribute(section, "data-case")
      {name, for(attr <- @idrefs, do: {attr, Floki.attribute(section, "[#{attr}]", attr)})}
    end
  end

  import Phoenix.Component, only: [sigil_H: 2]
  import LanternUI.Components.FileUpload

  test "two upload areas take the ids of their uploads" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.file_upload
        :for={ref <- ~w(a b)}
        upload={%Phoenix.LiveView.UploadConfig{name: :f, ref: ref}}
        on_cancel="x"
      />
      """)

    ids = html |> Floki.parse_fragment!() |> Floki.attribute("[id]", "id")
    assert ids == ~w(a-upload a b-upload b)
  end
end
