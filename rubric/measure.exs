# Q10 and Q11: MIX_ENV=test mix run rubric/measure.exs [file stem ...]
# Each scenario renders one component, then changes one attr or one item and measures what
# LiveView would send. Q10: at most 1,000 B or 10 % of the first render, whichever is larger.
# Q11: at most 2,000 B for the control plus 400 B for each repeated item.
defmodule Rubric.Measure do
  use Phoenix.Component
  use LanternUI
  use LanternUI.Agent
  alias Phoenix.LiveView.{Diff, Socket}

  @base %{n: "one", on: false, v: "a", errors: [], date: ~D[2026-12-01], page: 1, type: :line}

  # {file stem and maybe one of its components, repeated items, [what changes: new assigns], more first assigns}
  defp scenarios do
    options = for i <- 1..50, do: {"Country #{i}", "c#{i}"}
    rows = for i <- 1..50, do: %{id: i, name: "Row #{i}", qty: i, status: "ok"}

    meta = %{
      flop: %{order_by: [], order_directions: []},
      params: %{},
      current_page: 1,
      total_pages: 4,
      page_size: 50,
      total_count: 200
    }

    [
      {"button", 0, text: %{n: "two"}, disabled: %{on: true}},
      {"dropdown", 10, label: %{n: "two"}},
      {"menu", 10, label: %{n: "two"}},
      {"kbd", 0, keys: %{n: "two"}},
      {"form", 0, value: %{v: "b"}, error: %{errors: ["is invalid"]}},
      {"textarea", 0, value: %{v: "b"}, error: %{errors: ["is invalid"]}},
      {"select", 50, [value: %{v: "c2"}, disabled: %{on: true}], %{v: "c1", options: options}},
      {"autocomplete", 50, [value: %{v: "c2"}, disabled: %{on: true}],
       %{v: "c1", options: options}},
      {"checkbox", 0, checked: %{on: true}},
      {"file_preview", 100, name: %{n: "two.csv"}},
      {"radio", 5, value: %{v: "r2"}, label: %{n: "two"}},
      {"switch", 0, checked: %{on: true}, label: %{n: "two"}},
      {"color_input", 0, value: %{v: "#ffffff"}},
      {"slider", 0, value: %{page: 2}},
      {"calendar", 42, selected: %{date: ~D[2026-12-02]}},
      {"date_picker", 0, value: %{date: ~D[2026-12-02]}},
      {"date_picker date_time_picker", 0, value: %{date: ~D[2026-12-02]}},
      {"date_picker time_picker", 0, disabled: %{on: true}},
      # Two fields that share a calendar.
      {"date_picker date_range_picker", 2, value: %{date: ~D[2026-12-02]}},
      {"datetime_field", 0, value: %{date: ~D[2026-12-02]}},
      {"data_table", 50,
       [
         one_row: %{rows: List.update_at(rows, 10, &%{&1 | qty: 999})},
         page: %{meta: %{meta | current_page: 2}}
       ], %{rows: rows, meta: meta}},
      {"table", 50, [one_row: %{rows: List.update_at(rows, 10, &%{&1 | qty: 999})}],
       %{rows: rows}},
      {"sortable", 10, one_item: %{n: "two"}},
      {"list_row", 0, title: %{n: "two"}},
      {"chat_list", 50, [one_chat: %{rows: List.update_at(rows, 10, &%{&1 | qty: 49})}],
       %{rows: rows}},
      {"description_list", 5, one_item: %{n: "two"}},
      {"pagination", 7, page: %{page: 2}},
      {"charts", 270, [type: %{type: :area}, one_value: %{series: series(55)}],
       %{series: series()}},
      {"stat", 0, value: %{n: "two"}},
      {"timeline", 5, one_item: %{n: "two"}},
      {"log_view", 20, one_line: %{n: "two"}},
      {"progress", 0, value: %{page: 2}},
      {"alert", 0, title: %{n: "two"}},
      {"toast", 0, position: %{n: "two"}},
      {"badge", 0, text: %{n: "two"}},
      {"status_glyph", 0, label: %{n: "two"}},
      {"action_bar", 3, one_item: %{n: "two"}},
      {"media_tile", 0, alt: %{n: "two"}, selected: %{on: true}},
      {"post_card", 3, title: %{n: "two"}, date: %{date: ~D[2026-12-02]}},
      {"gallery", 5, one_item: %{n: "two"}, label: %{v: "b"}},
      {"picture_wall", 0, id: %{v: "b"}},
      {"cover", 0, image_src: %{n: "two"}},
      {"rise", 0, order: %{page: 2}},
      {"tilt", 0, text: %{n: "two"}},
      {"carousel", 10, one_item: %{n: "two"}, label: %{v: "b"}},
      {"thumbnail", 0, src: %{n: "two"}},
      {"meter", 0, value: %{page: 2}},
      {"navlist", 5, one_item: %{n: "two"}},
      {"toc", 20, one_item: %{n: "two"}},
      {"price_cell", 5, price: %{n: "two"}, selected: %{on: true}},
      {"host_badge", 0, host: %{n: "two"}},
      {"top_shell", 3, one_item: %{n: "two"}, body: %{v: "b"}},
      {"side_panel", 0, body: %{n: "two"}, open: %{on: true}},
      {"page", 0, body: %{n: "two"}},
      {"waterfall", 10, one_item: %{n: "two"}},
      {"empty_state", 0, title: %{n: "two"}},
      {"skeleton", 0, label: %{n: "two"}},
      {"loading", 0, label: %{n: "two"}},
      {"icon", 0, class: %{n: "two"}},
      {"modal", 0, body: %{n: "two"}, open: %{on: true}},
      {"alert_dialog", 0, body: %{n: "two"}, open: %{on: true}},
      {"sheet", 0, body: %{n: "two"}, open: %{on: true}},
      {"command", 10, one_item: %{n: "two"}, open: %{on: true}},
      {"popover", 0, body: %{n: "two"}},
      {"tooltip", 0, value: %{n: "two"}},
      {"layout", 10, one_item: %{n: "two"}},
      {"tabs", 3, active: %{v: "b"}, body: %{n: "two"}},
      {"breadcrumb", 3, one_item: %{n: "two"}},
      {"accordion", 5, body: %{n: "two"}},
      {"card", 0, title: %{n: "two"}},
      {"separator", 0, text: %{n: "two"}},
      {"message", 0, body: %{n: "two"}},
      {"message_scroller", 10, one_item: %{n: "two"}},
      {"avatar", 0, initials: %{n: "two"}},
      {"theme", 0, preset: %{n: "two"}},
      {"settings", 3, one_item: %{n: "two"}},
      {"split_pane", 0, body: %{n: "two"}},
      {"tree", 20, one_item: %{n: "two"}},
      {"diff_viewer", 20, one_line: %{n: "two"}},
      {"loading_state", 0, label: %{n: "two"}},
      {"text", 0, text: %{n: "two"}},
      {"thinking", 5, one_item: %{n: "two"}, state: %{v: "done"}},
      {"prompt_bar", 0, placeholder: %{n: "two"}, streaming: %{on: true}},
      {"chat", 5, one_item: %{n: "two"}, streaming: %{on: true}},
      {"search", 5, one_item: %{n: "two"}},
      {"sidebar_nav", 10, one_item: %{n: "two"}, active: %{v: "b"}},
      {"approval_card", 9, one_item: %{n: "two"}, done: %{on: true}},
      {"approval_expired", 0, state: %{v: "expired"}, reason: %{n: "two"}},
      {"agent_ask", 3, state: %{v: "working"}, title: %{n: "two"}, error: %{errors: ["No"]}},
      {"credential_setup", 2, state: %{v: "checking"}, error: %{n: "two"}},
      # 20 boxes and 19 lines
      {"flow_canvas", 39, one_box: %{n: "two"}, selected: %{v: "n3"}},
      {"copy_button", 0, value: %{n: "two"}},
      {"tags_input", 2, value: %{n: "two"}},
      {"toggle_group", 0, value: %{n: "two"}},
      {"file_upload", 0, label: %{n: "two"}},
      {"shortcut", 0, value: %{n: "two"}},
      {"collapsible", 0, header: %{n: "two"}, open: %{on: true}},
      {"relative_time", 0, datetime: %{date: ~D[2026-12-02]}},
      {"diagram", 0, source: %{n: "two"}},
      {"diff_table", 10, one_item: %{n: "two"}, excluded: %{page: 2}},
      {"filter_table", 10, one_item: %{n: "two"}, value: %{v: "done"}},
      {"records_table", 50, one_item: %{n: "two"}, selected: %{page: 3}},
      {"insight_cards", 2, one_item: %{n: "two"}},
      {"task_rows", 5, one_item: %{n: "two"}, state: %{v: "done"}},
      {"task_plan", 5, one_item: %{n: "two"}, state: %{v: "done"}},
      {"tool_chips", 5, one_item: %{n: "two"}, state: %{v: "done"}},
      {"agent_screen", 0, name: %{n: "two"}, cursor: %{page: 2}},
      {"agent_avatar", 0, name: %{n: "two"}, state: %{v: "done"}},
      {"streaming_text", 5, text: %{n: "one two"}, state: %{on: true}},
      {"context_cards", 5, one_item: %{n: "two"}},
      {"code_block", 20, one_item: %{n: "two"}},
      {"recommendation_card", 3, selected: %{v: "b"}, accepted: %{on: true}},
      {"selection_actions", 5, state: %{v: "working"}, text: %{n: "two"}},
      # 5 options, a tag, and the 5 rows of its menu
      {"automation_sentence", 11, value: %{n: "When {o1} o"}, state: %{v: "edited"}},
      {"fine_tune_card", 8, value: %{page: 2}, state: %{v: "edited"}},
      # 10 cards and 9 lines
      {"flowchart", 19, one_card: %{n: "two"}, selected: %{v: "s3"}},
      {"editable", 0, value: %{n: "two"}, error: %{errors: ["is invalid"]}},
      {"env_input", 0, help: %{n: "two"}, error: %{errors: ["is invalid"]}},
      {"field_rows", 5, one_item: %{n: "two"}, disabled: %{on: true}},
      {"selection_bar", 0, count: %{page: 2}},
      {"status_dot", 0, text: %{n: "two"}},
      {"prose", 0, body: %{n: "two"}},
      {"prose code", 0, code: %{n: "two"}},
      {"prose table", 0, body: %{n: "two"}},
      {"info_tip", 0, body: %{n: "two"}},
      {"secret_dialog", 0, body: %{n: "two"}},
      {"secret_dialog inline_secret", 0, body: %{n: "two"}},
      {"inline_form", 0, title: %{n: "two"}, error: %{on: true}},
      {"settings settings_table", 10,
       [one_row: %{rows: rows |> Enum.take(10) |> List.update_at(4, &%{&1 | qty: 999})}],
       %{rows: Enum.take(rows, 10)}},
      {"activity_feed", 20, one_item: %{n: "two"}},
      {"gantt", 40, one_item: %{n: "two"}, now: %{page: 2}},
      {"result_list", 5, one_item: %{n: "two"}},
      {"time_strip", 20, one_item: %{n: "two"}, now: %{page: 2}},
      {"filter_bar", 21, value: %{n: "two"}},
      {"board", 20, one_item: %{n: "two"}},
      {"browser_storage", 0, value: %{n: "two"}},
      {"steps", 5, one_item: %{n: "two"}, state: %{v: "done"}}
    ]
  end

  # With another value at one place when it is given.
  defp series(new \\ nil) do
    for s <- 1..3 do
      points =
        for i <- 1..90 do
          y = :math.sin(i / 9 + s) * 50 + s * 10
          %{x: i, y: if({s, i} == {2, 40} && new, do: new, else: y)}
        end

      %{id: "s#{s}", label: "S#{s}", points: points}
    end
  end

  defp html("button", assigns),
    do: ~H|<.button variant="solid" disabled={@on}>Save {@n}</.button>|

  defp html("badge", assigns), do: ~H|<.badge color="success">{@n}</.badge>|
  defp html("form", assigns), do: ~H|<.input name="q" label="Name" value={@v} errors={@errors} />|

  defp html("textarea", assigns),
    do: ~H|<.textarea name="q" label="Name" value={@v} errors={@errors} />|

  defp html("checkbox", assigns),
    do: ~H|<.checkbox id="c" name="c" label="Agree" checked={@on} />|

  defp html("switch", assigns), do: ~H|<.switch id="sw" name="sw" label={@n} checked={@on} />|

  defp html("color_input", assigns),
    do: ~H|<.color_input id="ci" name="c" label="Color" value={@v} />|

  defp html("slider", assigns), do: ~H|<.slider id="sl" name="s" label="Volume" value={@page} />|
  defp html("calendar", assigns), do: ~H|<.calendar id="cal" selected={@date} />|

  defp html("date_picker", assigns),
    do: ~H|<.date_picker id="dp" name="d" label="Date" value={@date} />|

  defp html("date_picker date_time_picker", assigns),
    do: ~H|<.date_time_picker id="dp" name="d" label="Date" value={@date} />|

  defp html("date_picker time_picker", assigns),
    do: ~H|<.time_picker id="dp" name="d" label="Time" value="08:45" disabled={@on} />|

  defp html("date_picker date_range_picker", assigns) do
    form = to_form(%{"from" => assigns.date, "to" => "2026-12-24"}, as: :period)
    assigns = assign(assigns, :form, form)
    ~H|<.date_range_picker label="Period" start_field={@form[:from]} end_field={@form[:to]} />|
  end

  defp html("kbd", assigns), do: ~H|<.kbd keys={["⌘", @n]} />|
  defp html("stat", assigns), do: ~H|<.stat_card id="st" label="Revenue" value={@n} />|
  defp html("alert", assigns), do: ~H|<.alert id="al" color="info" title={@n} />|
  defp html("toast", assigns), do: ~H|<.toast_group id="to" data-name={@n} />|
  defp html("progress", assigns), do: ~H|<.progress value={@page} label="Upload" />|
  defp html("status_glyph", assigns), do: ~H|<.status_glyph status="done" label={@n} />|

  defp html("action_bar", assigns) do
    ~H"""
    <.action_bar
      id="ab"
      actions={[%{id: "a", label: @n}, %{id: "b", label: "B"}, %{id: "c", label: "C"}]}
    />
    """
  end

  defp html("media_tile", assigns) do
    ~H|<.media_tile id="mt" image_src="/a.jpg" image_alt={@n} selectable selected={@on} on_select="x" />|
  end

  defp html("post_card", assigns) do
    ~H"""
    <.post_card
      title={@n}
      navigate="/posts/1"
      label="Billing"
      date={@date}
      author="Ada Lovelace"
      tags={["queues", "postgres", "jobs"]}
      summary="Each invoice is a job now."
    />
    """
  end

  defp html("thumbnail", assigns), do: ~H|<.thumbnail id="th" src={@n} alt="Soup" />|
  defp html("meter", assigns), do: ~H|<.meter value={@page} label="Disk" />|
  defp html("host_badge", assigns), do: ~H|<.host_badge host={@n} coming_soon />|

  defp html("navlist", assigns) do
    ~H"""
    <.navlist heading="Workspace">
      <.navlink navigate="/1" icon="home" active>{@n}</.navlink>
      <.navlink :for={i <- 2..5} navigate={"/#{i}"} icon="home">Page {i}</.navlink>
    </.navlist>
    """
  end

  defp html("price_cell", assigns) do
    ~H"""
    <.price_cell_group label="Condition">
      <.price_cell label="NM" price={@n} selected={@on} />
      <.price_cell :for={i <- 2..5} label={"C#{i}"} price="$4" />
    </.price_cell_group>
    """
  end

  defp html("top_shell", assigns) do
    ~H"""
    <.top_shell id="ts">
      <:brand>Acme</:brand>
      <:nav>
        <.top_nav_item label={@n} navigate="/1" active />
        <.top_nav_item :for={i <- 2..3} label="Page" navigate={"/#{i}"} />
      </:nav>
      <:search><.command_trigger target="search" /></:search>
      {@v}
    </.top_shell>
    """
  end

  defp html("side_panel", assigns) do
    ~H"""
    <.side_panel id="sp" open={@on} aria-label="Properties">
      <.side_panel_section title="Properties">{@n}</.side_panel_section>
    </.side_panel>
    """
  end

  defp html("page", assigns) do
    ~H"""
    <.page_container>
      <.detail_layout>
        <.page_section id="about" title="About">{@n}</.page_section>
        <:rail>
          <.page_section id="details" title="Details">Paid</.page_section>
        </:rail>
      </.detail_layout>
    </.page_container>
    """
  end

  defp html("waterfall", assigns) do
    ~H"""
    <.waterfall label="Step" ticks={[%{label: "0s", pct: 0}, %{label: "30s", pct: 50}]}>
      <.waterfall_lane label={@n} status="done" width={10} bar_label="3s" navigate="/1" />
      <.waterfall_lane
        :for={i <- 2..10}
        label={"Step #{i}"}
        status="done"
        width={10}
        bar_label="3s"
        navigate={"/#{i}"}
      />
    </.waterfall>
    """
  end

  defp html("empty_state", assigns),
    do: ~H|<.empty_state icon="folder" title={@n}>Nothing yet</.empty_state>|

  defp html("skeleton", assigns), do: ~H|<.skeleton label={@n} />|
  defp html("loading", assigns), do: ~H|<.loading label={@n} />|
  defp html("icon", assigns), do: ~H|<.icon name="check" class={@n} />|
  defp html("modal", assigns), do: ~H|<.modal id="m" open={@on}>Body {@n}</.modal>|
  defp html("sheet", assigns), do: ~H|<.sheet id="sh" title="Edit" open={@on}>Body {@n}</.sheet>|
  defp html("tooltip", assigns), do: ~H|<.tooltip id="tt" value={@n}><span>x</span></.tooltip>|
  defp html("separator", assigns), do: ~H|<.separator text={@n} />|
  defp html("avatar", assigns), do: ~H|<.avatar initials={@n} />|
  defp html("theme", assigns), do: ~H|<.theme id="th" preset={@n} />|

  defp html("charts", assigns),
    do: ~H|<.time_series_chart id="ch" type={@type} series={@series} />|

  defp html("list_row", assigns), do: ~H|<.list_row title={@n} identifier="#1" navigate="/1" />|

  defp html("chat_list", assigns) do
    ~H"""
    <.chat_list id="chats" on_search="find" count={50}>
      <.chat_item
        :for={row <- @rows}
        label={row.name}
        navigate={"/#{row.id}"}
        status="working"
        done={row.qty}
        total={50}
      />
    </.chat_list>
    """
  end

  defp html("select", assigns),
    do:
      ~H|<.select id="s" name="s" label="Country" options={@options} value={@v} disabled={@on} />|

  defp html("autocomplete", assigns) do
    ~H|<.autocomplete id="ac" name="s" label="Country" options={@options} value={@v} disabled={@on} />|
  end

  defp html("datetime_field", assigns),
    do: ~H|<.datetime_field id="df" name="d" mode={:date} value={to_string(@date)} />|

  defp html("pagination", assigns),
    do:
      ~H|<.pagination id="pg" meta={%{current_page: @page, total_pages: 7}} patch_fn={&"/?p=#{&1.page}"} />|

  defp html("card", assigns), do: ~H|<.card title={@n} description="Text">Body</.card>|

  defp html("dropdown", assigns) do
    ~H"""
    <.dropdown id="dd" label={@n}>
      <.dropdown_button :for={i <- 1..10}>Item {i}</.dropdown_button>
    </.dropdown>
    """
  end

  defp html("menu", assigns) do
    ~H"""
    <.menubar id="mn" label="Bar">
      <.menubar_menu id="mn-file" label={@n}>
        <.menu_item :for={i <- 1..10}>Item {i}</.menu_item>
      </.menubar_menu>
    </.menubar>
    """
  end

  defp html("file_preview", assigns) do
    ~H"""
    <.file_preview
      name={if @n == "one", do: "one.csv", else: @n}
      text={Enum.map_join(0..100, "\n", &"Item #{&1},#{&1}")}
    />
    """
  end

  defp html("radio", assigns) do
    ~H"""
    <.radio id="ra" name="r" value={@v} label={@n}>
      <:radio :for={i <- 1..5} value={"r#{i}"} label={"Option #{i}"} />
    </.radio>
    """
  end

  defp html("table", assigns) do
    ~H"""
    <.table>
      <.table_head>
        <:col>Name</:col><:col>Qty</:col>
      </.table_head>
      <.table_body>
        <.table_row :for={r <- @rows}>
          <:cell>{r.name}</:cell><:cell>{r.qty}</:cell>
        </.table_row>
      </.table_body>
    </.table>
    """
  end

  defp html("data_table", assigns) do
    ~H"""
    <.data_table id="dt" rows={@rows} meta={@meta} path="/x">
      <:col :let={r} label="Name" field={:name} sortable>{r.name}</:col>
      <:col :let={r} label="Qty" field={:qty} sortable>{r.qty}</:col>
      <:col :let={r} label="Status">{r.status}</:col>
    </.data_table>
    """
  end

  defp html("sortable", assigns) do
    ~H"""
    <.sortable id="so" key="list">
      <div :for={i <- 1..10} id={"so-#{i}"} data-sortable-id={i}>
        Item {if i == 5, do: @n, else: i}
      </div>
    </.sortable>
    """
  end

  defp html("description_list", assigns) do
    ~H"""
    <.description_list>
      <:item :for={i <- 1..5} label={"Label #{i}"}>{if i == 3, do: @n, else: i}</:item>
    </.description_list>
    """
  end

  defp html("timeline", assigns) do
    ~H"""
    <.timeline>
      <.timeline_item
        :for={i <- 1..5}
        status="done"
        label="Deployed"
        at="2h ago"
        title={if i == 3, do: @n, else: "Step #{i}"}
      />
    </.timeline>
    """
  end

  defp html("log_view", assigns) do
    ~H"""
    <.log_view id="lv" label="Log">
      <.log_line
        :for={i <- 1..20}
        at="12:00:00"
        severity="info"
        text={if i == 3, do: @n, else: "Line #{i}"}
      />
    </.log_view>
    """
  end

  defp html("alert_dialog", assigns) do
    ~H"""
    <.alert_dialog id="ad" open={@on}>
      <:title>Delete?</:title>
      <:description>Body {@n}</:description>
      <:cancel>Cancel</:cancel>
      <:actions>Delete</:actions>
    </.alert_dialog>
    """
  end

  defp html("command", assigns) do
    ~H"""
    <.command id="cm" open={@on}>
      <.command_item :for={i <- 1..10} value={"#{i}"}>{if i == 3, do: @n, else: i}</.command_item>
    </.command>
    """
  end

  defp html("popover", assigns) do
    ~H"""
    <.popover id="po">
      <button>Open</button><:content>Body {@n}</:content>
    </.popover>
    """
  end

  defp html("layout", assigns) do
    ~H"""
    <.app_shell id="sh">
      <:brand>App</:brand>
      <:sidebar>
        <.nav_item :for={i <- 1..10} label={if i == 3, do: @n, else: "Page #{i}"} navigate="/" />
      </:sidebar>
      Body
    </.app_shell>
    """
  end

  defp html("tabs", assigns) do
    ~H"""
    <.tabs id="t">
      <.tabs_list active_tab={@v}>
        <:tab name="a">A</:tab><:tab name="b">B</:tab><:tab name="c">C</:tab>
      </.tabs_list>
      <.tabs_panel name="a" active={@v == "a"}>A {@n}</.tabs_panel>
    </.tabs>
    """
  end

  defp html("settings", assigns) do
    ~H"""
    <.settings_page title="Settings">
      <.settings_section :for={i <- 1..3} title={"Section #{i}"}>
        {if i == 2, do: @n, else: "Body"}
      </.settings_section>
    </.settings_page>
    """
  end

  defp html("split_pane", assigns) do
    ~H"""
    <.split_pane id="sp" label="Width of the list">
      <:primary>List</:primary>
      <:secondary>{@n}</:secondary>
    </.split_pane>
    """
  end

  defp html("breadcrumb", assigns) do
    ~H"""
    <.breadcrumb>
      <:item navigate="/">Home</:item><:item navigate="/a">{@n}</:item><:item current>Here</:item>
    </.breadcrumb>
    """
  end

  defp html("gallery", assigns) do
    ~H"""
    <.gallery id="ga" label={"L #{@v}"}>
      <:image :for={i <- 1..5} src={"/#{i}.png"} alt={"Picture #{i}"}>
        {if i == 3, do: @n, else: "C #{i}"}
      </:image>
    </.gallery>
    """
  end

  defp html("picture_wall", assigns) do
    ~H|<.picture_wall id="pw" images={["/a.png"]} rows={1} data-x={@v} />|
  end

  defp html("cover", assigns), do: ~H|<.cover name="Harbor" image_src={@n} />|
  defp html("rise", assigns), do: ~H|<.rise order={@page}>A</.rise>|
  defp html("tilt", assigns), do: ~H|<.tilt id="ti">{@n}</.tilt>|

  defp html("carousel", assigns) do
    ~H"""
    <.carousel id="ca" label={"L #{@v}"}>
      <:item :for={i <- 1..10}>{if i == 3, do: @n, else: "Card #{i}"}</:item>
    </.carousel>
    """
  end

  defp html("toc", assigns) do
    ~H"""
    <.toc id="toc">
      <:item :for={i <- 1..20} for={"part-#{i}"}>{if i == 3, do: @n, else: "Part #{i}"}</:item>
      Text
    </.toc>
    """
  end

  defp html("accordion", assigns) do
    ~H"""
    <.accordion id="ac">
      <.accordion_item :for={i <- 1..5} id={"ac-#{i}"}>
        <:header>H {i}</:header><:panel>P {@n}</:panel>
      </.accordion_item>
    </.accordion>
    """
  end

  defp html("message", assigns) do
    ~H"""
    <.message>
      <:header>Ada</:header>{@n}
    </.message>
    """
  end

  defp html("message_scroller", assigns) do
    ~H"""
    <.message_scroller id="ms" label="Chat">
      <.message_scroller_item :for={i <- 1..10} id={"ms-#{i}"}>
        {if i == 3, do: @n, else: "Message #{i}"}
      </.message_scroller_item>
    </.message_scroller>
    """
  end

  defp html("tree", assigns) do
    ~H"""
    <.tree :let={t} id="tr" label="Files">
      <.tree_item
        :for={i <- 1..20}
        tree={t}
        id={"tr-#{i}"}
        label={if i == 5, do: @n, else: "Node #{i}"}
        checked={i > 5}
      />
    </.tree>
    """
  end

  defp html("diff_viewer", assigns) do
    ~H"""
    <.diff_viewer
      id="dv"
      old={Enum.map_join(1..20, "\n", &"Line #{&1}")}
      new={Enum.map_join(1..20, "\n", &if(&1 == 10, do: "Line #{@n}", else: "Line #{&1}"))}
    />
    """
  end

  defp html("loading_state", assigns),
    do: ~H|<.loading_state id="ls" label={@n} started_at={~U[2026-12-01 09:00:00Z]} />|

  defp html("text", assigns) do
    ~H"""
    <.shimmer>{@n}</.shimmer>
    <.entity_chip name={@n} />
    <.pill dot>{@n}</.pill>
    """
  end

  defp html("thinking", assigns) do
    ~H"""
    <.thinking id="th" state={if(@v == "done", do: "done", else: "working")}>
      <:step :for={i <- 1..5} detail="6 files">{if i == 3, do: @n, else: "Step #{i}"}</:step>
    </.thinking>
    """
  end

  defp html("prompt_bar", assigns),
    do: ~H|<.prompt_bar id="pb" on_send="send" placeholder={@n} streaming={@on} on_stop="stop" />|

  defp html("chat", assigns) do
    ~H"""
    <.chat id="ch" streaming={@on}>
      <.chat_message :for={i <- 1..5} id={"m#{i}"} title="Sales">
        {if i == 3, do: @n, else: "Message #{i}"}
      </.chat_message>
    </.chat>
    """
  end

  defp html("search", assigns) do
    ~H"""
    <.search id="se">
      <:result :for={i <- 1..5} value={i}>{if i == 3, do: @n, else: "Result #{i}"}</:result>
    </.search>
    """
  end

  defp html("sidebar_nav", assigns) do
    ~H"""
    <.sidebar_nav id="sn">
      <:chat
        :for={i <- 1..10}
        label={if i == 3, do: @n, else: "Chat #{i}"}
        active={i == if(@v == "b", do: 2, else: 1)}
        on_click="open"
      />
    </.sidebar_nav>
    """
  end

  defp html("approval_card", assigns) do
    ~H"""
    <.approval_card id="ac" label="Launch" on_submit="go" done={if @on, do: "Sent"}>
      <:page :for={i <- 1..3} id={i} title={if i == 2, do: @n, else: "Question #{i}"}>
        <.choices name={"q#{i}"} options={["Food trucks", "Freezers", "Scoop shops"]} other="Else" />
      </:page>
    </.approval_card>
    """
  end

  defp html("approval_expired", assigns) do
    ~H"""
    <.approval_expired
      id="ae"
      title="Send the order?"
      state={if @v == "expired", do: "expired", else: "waiting"}
      reason={@n}
      expires_at={~U[2026-12-01 09:00:00Z]}
      on_submit="go"
    >
      12 tubs
    </.approval_expired>
    """
  end

  defp html("agent_ask", assigns) do
    ~H"""
    <.agent_ask
      id="ask"
      type="choice"
      title={@n}
      options={["Food trucks", "Freezers", "Scoop shops"]}
      state={if @v == "working", do: "working", else: "waiting"}
      error={List.first(@errors)}
      on_submit="go"
    >
      The first market decides the packaging.
    </.agent_ask>
    """
  end

  defp html("credential_setup", assigns) do
    ~H"""
    <.credential_setup
      id="cs"
      title="Connect chat"
      state={if @v == "checking", do: "checking", else: "editing"}
      on_submit="go"
    >
      <:field name="token" label="Bot token" description="Permissions" prefix="xoxb-" error={@n} />
      <:field name="secret" label="Signing secret" pattern="[a-f0-9]{32}" />
    </.credential_setup>
    """
  end

  defp html("tags_input", assigns),
    do: ~H|<.tags_input name="tags" label="Tags" value={["bug", @n]} />|

  defp html("toggle_group", assigns) do
    ~H"""
    <.toggle_group name="days" label="Days" value={[@n]}>
      <:toggle value="one">One</:toggle>
      <:toggle value="two">Two</:toggle>
    </.toggle_group>
    """
  end

  defp html("file_upload", assigns) do
    ~H"""
    <.file_upload
      upload={%Phoenix.LiveView.UploadConfig{name: :f, ref: "f-ref"}}
      on_cancel="x"
      label={@n}
    />
    """
  end

  defp html("shortcut", assigns), do: ~H|<.shortcut id="sc" key="c" phx-value-n={@n} />|
  defp html("copy_button", assigns), do: ~H|<.copy_button id="cb" value={@n} />|

  defp html("collapsible", assigns) do
    ~H"""
    <.collapsible open={@on}>
      <:header>{@n}</:header>
      Text
    </.collapsible>
    """
  end

  defp html("diagram", assigns),
    do: ~H|<.diagram id="dg" label="Order flow" source={"flowchart LR\n  Cart --> #{@n}"} />|

  defp html("relative_time", assigns),
    do: ~H|<.relative_time id="rt" datetime={NaiveDateTime.new!(@date, ~T[12:00:00])} />|

  defp html("flow_canvas", assigns) do
    ~H"""
    <.flow_canvas
      id="fc"
      label="Services"
      on_connect="connect"
      on_select="select"
      selected={@v}
      nodes={
        for i <- 1..20,
            do: %{
              id: "n#{i}",
              label: if(i == 5, do: @n, else: "Box #{i}"),
              output: "x",
              accepts: ["x"]
            }
      }
      edges={for i <- 2..20, do: %{source: "n#{div(i, 2)}", target: "n#{i}"}}
    />
    """
  end

  defp html("diff_table", assigns) do
    ~H"""
    <.diff_table
      id="dt"
      title="Menu"
      rows={for i <- 1..10, do: %{id: i, change: if(rem(i, 4) == 0, do: "added")}}
      excluded={[@page * 4]}
      on_toggle="toggle"
    >
      <:col :let={row} label="Flavor">{if row.id == 3, do: @n, else: "Flavor #{row.id}"}</:col>
      <:col :let={row} label="Supplier">Supplier {row.id}</:col>
    </.diff_table>
    """
  end

  defp html("filter_table", assigns) do
    ~H"""
    <.filter_table
      id="ft"
      label="Tasks"
      rows={for i <- 1..10, do: %{id: i, status: if(rem(i, 2) == 0, do: "done", else: "todo")}}
      value={@v}
      on_change="filter"
    >
      <:filter value="todo" color="warning">To do</:filter>
      <:filter value="done" color="success">Done</:filter>
      <:col :let={row} label="Task">{if row.id == 3, do: @n, else: "Task #{row.id}"}</:col>
      <:col label="Status" />
    </.filter_table>
    """
  end

  defp html("records_table", assigns) do
    ~H"""
    <.records_table
      id="rt"
      label="Companies"
      rows={
        for i <- 1..50, do: %{id: i, name: "Company #{i}", note: if(i == 3, do: @n, else: "Note")}
      }
      selected={[@page]}
      on_select="select"
      on_sort="sort"
    >
      <:col :let={row} label="Company" key="name" sortable>{row.name}</:col>
      <:col :let={row} label="Links">company-{row.id}.example.com</:col>
      <:col :let={row} label="Note">{row.note}</:col>
    </.records_table>
    """
  end

  defp html("insight_cards", assigns) do
    ~H"""
    <.insight_cards id="ic">
      <:card>
        <p>{@n}</p>
        <.insight_chart id="ic1" label="Trend">
          <:series name="Mint" values={[3, 1, 4, 1, 5]} />
        </.insight_chart>
      </:card>
      <:card>
        <p>Two</p>
      </:card>
    </.insight_cards>
    """
  end

  defp html("task_rows", assigns) do
    ~H"""
    <.task_rows>
      <.task_row
        :for={i <- 1..5}
        id={"tr-#{i}"}
        state={if(i == 3 and @v == "done", do: "done", else: "running")}
      >
        {if i == 3, do: @n, else: "Task #{i}"}
        <:step detail="sent">Draft</:step>
      </.task_row>
    </.task_rows>
    """
  end

  defp html("task_plan", assigns) do
    ~H"""
    <.task_plan
      id="tp"
      title="Restock"
      state={if(@v == "done", do: "done", else: "running")}
      on_stop="stop"
    >
      <:step :for={i <- 1..5} id={i} state="done">{if i == 3, do: @n, else: "Step #{i}"}</:step>
    </.task_plan>
    """
  end

  defp html("tool_chips", assigns) do
    ~H"""
    <.tool_chips id="tc" label="5 tool calls" open={@v != "done"}>
      <:tool :for={i <- 1..5} label={if i == 3, do: @n, else: "Edit #{i}"} target="a.ex" output="+a" />
    </.tool_chips>
    """
  end

  defp html("agent_screen", assigns),
    do: ~H|<.agent_screen id="as" name={@n} cursor={{@page, 20}} />|

  defp html("agent_avatar", assigns),
    do:
      ~H|<.agent_avatar id="aa" name={@n} state={if(@v == "done", do: "idle", else: "working")} />|

  defp html("streaming_text", assigns) do
    ~H"""
    <.streaming_text id="st" streaming={@on} on_retry="again" on_feedback="rate">
      <p>{@n}</p>
      <:source :for={i <- 1..3} title={"Page #{i}"} href={"https://example.com/#{i}"} image="/a.svg" />
      <:follow_up :for={i <- 1..2} on_click="ask">Question {i}</:follow_up>
    </.streaming_text>
    """
  end

  defp html("context_cards", assigns) do
    ~H"""
    <.context_cards label="Found" count={5}>
      <:card :for={i <- 1..5} title={"Rule #{i}"} source="rules.pdf" badge="PDF" href="/rules">
        {if i == 3, do: @n, else: "Text #{i}"}
      </:card>
    </.context_cards>
    """
  end

  defp html("code_block", assigns) do
    lines = for i <- 1..20, do: if(i == 7, do: "call(#{assigns.n})", else: "line(#{i})")
    assigns = assign(assigns, :code, Enum.join(lines, "\n"))
    ~H|<.code_block id="cb" filename="a.ex" code={@code} />|
  end

  defp html("recommendation_card", assigns) do
    ~H"""
    <.recommendation_card id="rc" title="Order?" selected={@v} accepted={@on} on_accept="order">
      <:option value="a" title="Cones" confidence={3}>Order cones</:option>
      <:option value="b" title="Cups" confidence={2}>Order cups</:option>
      <:option value="c" title="All">Order it all</:option>
    </.recommendation_card>
    """
  end

  defp html("selection_actions", assigns) do
    ~H"""
    <.selection_actions id="sa" on_action="edit" state={if(@v == "a", do: "idle", else: @v)}>
      <p id="sa-p">{@n}</p>
      <:action :for={i <- 1..5} name={"do-#{i}"} more={i > 2}>Do {i}</:action>
    </.selection_actions>
    """
  end

  defp html("automation_sentence", assigns) do
    ~H"""
    <.automation_sentence
      id="as"
      value={if @n == "one", do: "When {o1} ", else: @n}
      on_change="write"
      on_toggle="toggle"
      enabled={if(@v == "edited", do: true)}
    >
      <:option :for={i <- 1..5} value={"o#{i}"} label={"option #{i}"} kind="trigger" after="when" />
    </.automation_sentence>
    """
  end

  defp html("fine_tune_card", assigns) do
    ~H"""
    <.fine_tune_card id="ft" title="Card" on_change="tune" state={if(@v == "edited", do: @v)}>
      <:choice name="layout" label="Layout" value="Row" options={["Row", "Grid"]} />
      <:number :for={i <- 1..4} name={"n#{i}"} label="Width" value={if i == 1, do: @page, else: i} />
      <:select name="type" label="Type" value="Classic" options={["Classic"]} />
    </.fine_tune_card>
    """
  end

  defp html("flowchart", assigns) do
    ~H"""
    <.flowchart id="fw" label="New orders" on_select="select" selected={@v}>
      <:step
        :for={i <- 1..10}
        id={"s#{i}"}
        kind="Step"
        title={if i == 5, do: @n, else: "Step #{i}"}
        icon="inbox"
      />
    </.flowchart>
    """
  end

  defp html("status_dot", assigns), do: ~H|<.status_dot color="success">{@n}</.status_dot>|
  defp html("prose code", assigns), do: ~H|<.prose_code id="pc" code={@n} />|
  defp html("prose table", assigns), do: ~H|<.prose_table>
  <table>
    <tbody>
      <tr>
        <td>{@n}</td>
      </tr>
    </tbody>
  </table>
</.prose_table>|
  defp html("prose", assigns), do: ~H|<.prose>
  <p>{@n}</p>
</.prose>|
  defp html("info_tip", assigns), do: ~H|<.info_tip id="it" label="About">{@n}</.info_tip>|

  defp html("secret_dialog", assigns),
    do: ~H|<.secret_dialog id="sd" title="Key">{@n}</.secret_dialog>|

  defp html("secret_dialog inline_secret", assigns),
    do: ~H|<.inline_secret id="sd" title="Key">{@n}</.inline_secret>|

  defp html("inline_form", assigns) do
    ~H"""
    <.inline_form
      id="f"
      title={@n}
      confirm="Website"
      error={@on && "It is in use."}
      on_submit="delete"
      on_cancel="cancel"
    />
    """
  end

  defp html("settings settings_table", assigns) do
    ~H"""
    <.settings_table id="t">
      <.setting_row :for={row <- @rows} label={row.name}>{row.qty}</.setting_row>
    </.settings_table>
    """
  end

  defp html("editable", assigns),
    do:
      ~H|<.editable id="ed" label="Name" value={@n} on_save="save" error={List.first(@errors)} />|

  defp html("selection_bar", assigns) do
    ~H"""
    <.selection_bar count={@page} on_clear="clear"><.button>Archive</.button></.selection_bar>
    """
  end

  defp html("env_input", assigns) do
    ~H|<.env_input id="env" name="env" label="Variables" help_text={@n} errors={@errors} />|
  end

  defp html("field_rows", assigns) do
    ~H"""
    <.field_rows
      rows={for i <- 1..5, do: if(i == 3, do: @n, else: i)}
      label="E-mails"
      on_add="add"
      on_remove="remove"
      disabled={@on}
    >
      <:row :let={email}><.input name="emails[]" value={email} aria-label="E-mail" /></:row>
    </.field_rows>
    """
  end

  defp html("activity_feed", assigns) do
    ~H"""
    <.activity_feed id="f" label="Activity" follow>
      <.activity_item :for={i <- 1..20} id={"a-#{i}"} icon="check" at={~U[2026-12-01 10:00:00Z]}>
        {if i == 5, do: @n, else: "Packed box #{i}"}
      </.activity_item>
    </.activity_feed>
    """
  end

  defp html("result_list", assigns) do
    ~H"""
    <.result_list label="Known">
      <:result :for={i <- 1..5} title={"Check #{i}"} status="done">
        {if i == 3, do: @n, else: "passed"}
      </:result>
    </.result_list>
    """
  end

  defp html("gantt", assigns) do
    ~H"""
    <.gantt
      id="g"
      label="Jobs"
      now={DateTime.add(~U[2026-12-01 12:00:00Z], @page)}
      from={~U[2026-11-30 12:00:00Z]}
    >
      <.gantt_row
        :for={i <- 1..20}
        from={~U[2026-11-30 12:00:00Z]}
        id={"g-#{i}"}
        title={if i == 5, do: @n, else: "Job #{i}"}
        bars={[%{from: ~U[2026-12-01 10:00:00Z], to: ~U[2026-12-01 11:00:00Z], label: "Done"}]}
      />
    </.gantt>
    """
  end

  defp html("time_strip", assigns) do
    ~H"""
    <.time_strip
      id="s"
      label="Build"
      from={~U[2026-12-01 10:00:00Z]}
      to={DateTime.add(~U[2026-12-01 12:00:00Z], @page)}
      steps={
        for i <- 0..19 do
          from = DateTime.add(~U[2026-12-01 10:00:00Z], i * 5, :minute)
          label = if i == 5, do: @n, else: "Step #{i}"
          %{label: label, from: from, to: DateTime.add(from, 5, :minute)}
        end
      }
    />
    """
  end

  defp html("filter_bar", assigns) do
    ~H"""
    <.filter_bar on_change="filter">
      <:filter key="k" label="K" options={for i <- 1..20, do: {"Option #{i}", i}} value={@n} />
    </.filter_bar>
    """
  end

  defp html("board", assigns) do
    ~H"""
    <.board :let={b} id="b" label="Orders" on_drop="move">
      <.board_column board={b} key="new" title="New" count={20}>
        <.board_card :for={i <- 1..20} id={"b-#{i}"} value={i} patch={"/orders/#{i}"}>
          {if i == 5, do: @n, else: "Order #{i}"}
          <:footer>Ada</:footer>
        </.board_card>
      </.board_column>
    </.board>
    """
  end

  defp html("browser_storage", assigns), do: ~H|<.browser_storage key={@n} on_load="kept" />|

  defp html("steps", assigns) do
    ~H"""
    <.steps label="Progress">
      <:step :for={i <- 1..5} state={if i == 2, do: @v, else: "todo"}>
        {if i == 5, do: @n, else: "Step #{i}"}
      </:step>
    </.steps>
    """
  end

  def run(only) do
    for scenario <- scenarios(),
        [stem | _] = String.split(elem(scenario, 0)),
        only == [] or stem in only do
      {name, items, changes, extra} =
        case scenario do
          {name, items, changes} -> {name, items, changes, %{}}
          full -> full
        end

      measure(name, items, changes, Map.merge(@base, extra))
      stem
    end
    |> then(&(only -- &1))
    |> Enum.each(&IO.puts("#{&1}: no scenario in measure.exs, so Q10 and Q11 are no"))
  end

  defp measure(stem, items, changes, assigns) do
    first = html(stem, Map.put(assigns, :__changed__, nil))
    bytes = first |> Phoenix.HTML.Safe.to_iodata() |> IO.iodata_length()

    {diff, prints, components} =
      Diff.render(%Socket{}, first, Diff.new_fingerprints(), Diff.new_components())

    payload = size(diff)
    limit = max(1000, div(payload, 10))

    patches =
      for {what, change} <- changes do
        changed = Map.new(change, fn {key, _} -> {key, true} end)
        rendered = html(stem, assigns |> Map.merge(change) |> Map.put(:__changed__, changed))
        {diff, _, _} = Diff.render(%Socket{}, rendered, prints, components)
        {what, size(diff)}
      end

    sent = Enum.map_join(patches, ", ", fn {what, bytes} -> "#{what} #{bytes} B" end)
    small? = Enum.all?(patches, fn {_, bytes} -> bytes <= limit end)
    IO.puts("Q10 #{stem}: #{sent}; first #{payload} B, limit #{limit} B -> #{verdict(small?)}")

    budget = 2000 + 400 * items
    what = if items > 0, do: " with #{items} items"
    IO.puts("Q11 #{stem}: #{bytes} B#{what}, limit #{budget} B -> #{verdict(bytes <= budget)}")
  end

  defp verdict(true), do: "yes"
  defp verdict(false), do: "no"

  # Bytes of a diff as sent, near enough: 4 B for each key and its punctuation.
  defp size(%{} = map), do: Enum.reduce(map, 0, fn {_, value}, sum -> sum + 4 + size(value) end)
  defp size(text) when is_binary(text), do: byte_size(text)
  defp size(value) when is_number(value) or is_atom(value), do: 2

  defp size(list) when is_list(list) do
    IO.iodata_length(list)
  rescue
    ArgumentError -> list |> Enum.map(&size/1) |> Enum.sum()
  end

  defp size(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> size()
end

Rubric.Measure.run(System.argv())
