defmodule LanternUI.AppPartsTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest
  alias Phoenix.LiveView.JS

  defp doc(fun, assigns \\ %{}), do: fun |> render_component(assigns) |> Floki.parse_fragment!()
  defp text(doc, at), do: doc |> Floki.find(at) |> Floki.text() |> String.trim()

  describe "table" do
    defp head(assigns) do
      ~H"""
      <table>
        <.table_head sort={@sort} patch_fn={&"/p?sort=#{&1}"}>
          <:col sort="name">Name</:col>
          <:col sort="cost" sort_first="desc" numeric>Cost</:col>
          <:col>Region</:col>
        </.table_head>
      </table>
      """
    end

    defp sort(sort) do
      doc = doc(&head/1, sort: sort)
      {Floki.attribute(doc, "th", "aria-sort"), Floki.attribute(doc, "th a", "href")}
    end

    test "a sorted header says its order and links to the next one" do
      assert sort(nil) == {["none", "none"], ["/p?sort=name", "/p?sort=-cost"]}
      assert sort("name") == {["ascending", "none"], ["/p?sort=-name", "/p?sort=-cost"]}
      assert sort("-cost") == {["none", "descending"], ["/p?sort=name", "/p?sort=cost"]}
    end

    test "the empty row has an id only when the body has one" do
      doc =
        doc(fn assigns ->
          ~H"""
          <table>
            <.table_body id="orders" phx-update="stream">
              <:empty>None yet</:empty>
            </.table_body>
            <.table_body>
              <:empty>None</:empty>
            </.table_body>
          </table>
          """
        end)

      assert Floki.attribute(doc, "tr.lui-tr-empty", "id") == ["orders-empty"]
      assert text(doc, "#orders-empty td") == "None yet"
    end

    test "a linked row is named by its first cell and keeps the controls of the others" do
      doc =
        doc(fn assigns ->
          ~H"""
          <table>
            <tbody>
              <.table_row navigate="/a">
                <:cell truncate>Lamp</:cell>
                <:cell><button>Ship</button></:cell>
              </.table_row>
              <.table_row>
                <:cell>Chair</:cell>
              </.table_row>
            </tbody>
          </table>
          """
        end)

      assert text(doc, "tr.lui-row-linked > td.lui-td-truncate > div > a[href='/a']") == "Lamp"
      assert length(Floki.find(doc, "a")) == 1
      assert text(doc, "td > button") == "Ship"
    end
  end

  describe "settings" do
    test "areas have headings, and the select has the same order as the links" do
      doc =
        doc(fn assigns ->
          ~H"""
          <.settings_page layout="stacked" panel="wide">
            <:nav patch="/">Start</:nav>
            <:nav patch="/a" group="Team" icon="folder">General</:nav>
            <:nav patch="/b" group="Team" active>Members</:nav>
            Body
          </.settings_page>
          """
        end)

      assert text(doc, ".lui-settings-nav-group") == "Team"
      names = &Enum.map(Floki.find(doc, &1), fn node -> node |> Floki.text() |> String.trim() end)
      assert names.(".lui-settings-nav-item") == ["Start", "General", "Members"]
      assert names.("select option") == ["Start", "General", "Members"]
      assert text(doc, "option[selected]") == "Members"
      assert Floki.attribute(doc, "optgroup", "label") == ["Team"]
    end

    test "a section has a hint, buttons at its title and grey lines while it loads" do
      doc =
        doc(fn assigns ->
          ~H"""
          <.settings_section title="Members" hint="Owners invite." loading>
            <:title_actions><button>Invite</button></:title_actions>
            Ada
          </.settings_section>
          """
        end)

      assert Floki.attribute(doc, ".lui-info-tip-button", "aria-label") == ["About Members"]
      assert text(doc, ".lui-settings-section-end") == "Invite"
      assert Floki.find(doc, "[aria-busy=true] .lui-settings-skeleton") |> length() == 3
      refute Floki.text(doc) =~ "Ada"
    end

    test "a setting without on_change is no form, and saved can be your own words" do
      doc =
        doc(fn assigns ->
          ~H"""
          <.setting label="Plan">Team</.setting>
          <.setting for="s" label="Report" on_change="save" saved="From Monday on">
            <input id="s" />
          </.setting>
          """
        end)

      assert text(doc, "div.lui-setting > .lui-setting-value") == "Team"
      assert length(Floki.find(doc, "form")) == 1
      assert text(doc, "form .lui-setting-status") == "From Monday on"
      assert Floki.attribute(doc, "label", "for") == ["s"]
    end
  end

  test "form_status says saved, your words, or why not" do
    status = &(doc(fn assigns -> ~H"<.form_status {assigns} />" end, &1) |> text("[role=status]"))
    assert status.(saved: false) == ""
    assert status.(saved: true) == "Saved"
    assert status.(saved: "Live in a minute") == "Live in a minute"
    assert status.(saved: true, error: "Taken") == "Taken"
  end

  test "info_tip is a named button, status_dot says its color in words" do
    doc =
      doc(fn assigns ->
        ~H"""
        <.info_tip id="roles" label="About roles">Owners delete.</.info_tip>
        <.status_dot color="danger" pulse label="Offline" />
        """
      end)

    assert Floki.attribute(doc, "button", "aria-label") == ["About roles"]
    assert text(doc, ".lui-info-tip-panel") =~ "Owners delete."
    assert [dot] = Floki.find(doc, ".lui-status-dot[data-color=danger][data-pulse]")
    assert text(dot, ".lui-sr-only") == "Offline"
  end

  describe "relative_time" do
    @at ~U[2024-12-23 15:41:07Z]

    test "the date and time themselves, in UTC until the browser knows better" do
      for {format, text} <- [
            {"datetime", "Dec 23, 2024, 3:41 PM"},
            {"date", "Dec 23, 2024"},
            {"time", "3:41:07 PM"},
            {"full", "Dec 23, 2024, 3:41:07 PM"},
            {"numeric", "12/23/2024"},
            {"numeric_full", "12/23/2024, 3:41:07 PM"}
          ] do
        doc = doc(&relative_time/1, datetime: @at, format: format)
        assert text(doc, "time[data-format=#{format}]") == text
      end
    end

    test "nothing, or your word, for nil" do
      assert doc(&relative_time/1, datetime: nil) == []
      assert doc(&relative_time/1, datetime: nil, empty: "Never") |> Floki.text() == "Never"
    end
  end

  test "a link button keeps the aria-label it is given" do
    doc = doc(fn assigns -> ~H|<.button href="/x" aria-label="Open the docs">Docs</.button>| end)
    assert Floki.attribute(doc, "a", "aria-label") == ["Open the docs"]
  end

  describe "dialogs" do
    test "a modal reads its description, and its footer is outside what scrolls" do
      doc =
        doc(fn assigns ->
          ~H"""
          <.modal id="m" title="Invite" size="lg">
            <:description>By email</:description>
            Body
            <:footer><button>Send</button></:footer>
          </.modal>
          """
        end)

      assert Floki.attribute(doc, ".lui-modal-panel", "data-size") == ["lg"]
      assert [id] = Floki.attribute(doc, ".lui-modal-description", "id")
      assert Floki.attribute(doc, ".lui-modal-panel", "aria-describedby") == [id]
      assert text(doc, ".lui-modal-body") == "Body"
      assert text(doc, ".lui-modal-panel > .lui-modal-footer") == "Send"
    end

    test "an alert_dialog sends its own fields without a name to type" do
      doc =
        doc(fn assigns ->
          ~H"""
          <.alert_dialog id="a" on_confirm="delete" error="Wrong password">
            <:title>Delete?</:title>
            <:description>Gone for good.</:description>
            <:actions><button>Delete</button></:actions>
            <:cancel><button>Cancel</button></:cancel>
            <:fields><input name="password" /></:fields>
          </.alert_dialog>
          """
        end)

      assert Floki.attribute(doc, "form", "phx-submit") == ["delete"]
      assert Floki.attribute(doc, "form input", "name") == ["password"]
      assert text(doc, ".lui-error") == "Wrong password"
    end
  end

  describe "data_table with rows below rows" do
    defp tasks(assigns) do
      ~H"""
      <.data_table
        id="tasks"
        rows={[%{id: 1, d: 0}, %{id: 2, d: 1}, %{id: 3, d: 2}, %{id: 4, d: 1}, %{id: 5, d: 0}]}
        meta={%{flop: %{}, params: %{}, total_count: 5}}
        path="/tasks"
        pagination={false}
        row_depth={& &1.d}
        row_open={@open}
        row_navigate={&"/tasks/#{&1.id}"}
      >
        <:col :let={task} label="Title" truncate>Task {task.id}</:col>
        <:stacked :let={task}>Line {task.id}</:stacked>
      </.data_table>
      """
    end

    test "starts closed, and only rows with rows below have a button" do
      doc = doc(&tasks/1, open: nil)
      assert Floki.attribute(doc, "tbody tr", "data-depth") == ~w(0 1 2 1 0)
      assert Floki.attribute(doc, "tr[hidden]", "data-row") == ~w(2 3 4)
      assert length(Floki.find(doc, "[data-part=tree-toggle][aria-expanded=false]")) == 2
      assert text(doc, "tr[data-row='3'] .lui-tree-main .lui-dt-stacked") == "Line 3"
    end

    test "a closed row inside an open one hides only its own" do
      doc = doc(&tasks/1, open: &(&1.id == 1))
      assert Floki.attribute(doc, "tr[hidden]", "data-row") == ["3"]
      assert Floki.attribute(doc, "[data-open]", "aria-expanded") == ["true"]
    end

    test "the link of the row has the name of the first cell" do
      doc = doc(&tasks/1, open: nil)
      [id | _] = Floki.attribute(doc, ".lui-row-link", "aria-labelledby")
      assert text(doc, "##{id}") =~ "Task 1"
    end
  end

  describe "select" do
    defp status(assigns) do
      ~H"""
      <.select
        id="s"
        name="s"
        value="todo"
        native={@native}
        variant="text"
        options={[
          {"Open", [%{label: "To do", value: "todo", mark: "!"}, "Doing"]},
          {"Closed", [{"Done", "done"}]}
        ]}
      >
        <:option :let={option}><b>{option[:mark]}</b>{option.label}</:option>
      </.select>
      """
    end

    test "groups, content of its own in the list and on the button" do
      doc = doc(&status/1, native: false)
      assert Floki.attribute(doc, "[role=group]", "aria-label") == ["Open", "Closed"]
      assert text(doc, "[role=group]:first-child [aria-selected=true] b") == "!"
      assert text(doc, ".lui-select-value b") == "!"
      assert Floki.attribute(doc, "[role=option]", "data-label") == ["To do", "Doing", "Done"]
      assert Floki.attribute(doc, "select option[selected]", "value") == ["todo"]
      assert Floki.find(doc, ".lui-field[data-variant=text]") != []
    end

    test "native has optgroups" do
      doc = doc(&status/1, native: true)
      assert Floki.attribute(doc, "optgroup", "label") == ["Open", "Closed"]
      assert Floki.attribute(doc, "optgroup option", "value") == ["todo", "Doing", "done"]
    end
  end

  describe "editable" do
    test "a text with a button, and a closed field with the same value" do
      doc = doc(&editable/1, value: "Lamp", label: "Title", on_save: "rename", tag: "h1")
      assert text(doc, "h1 > button") == "Lamp"
      assert Floki.attribute(doc, "input[hidden]", "value") == ["Lamp"]
      assert Floki.attribute(doc, "input", "aria-label") == ["Title"]
    end

    test "empty it has a name and an invitation, disabled it is only text" do
      empty = doc(&editable/1, value: nil, label: "Parent", on_save: "x")
      assert text(empty, "button") =~ ~r/Parent\s*Add/
      off = doc(&editable/1, value: "Lamp", label: "Title", on_save: "x", disabled: true)
      assert Floki.find(off, "button, input, [phx-hook]") == []
      assert text(off, ".lui-editable-text") == "Lamp"
    end

    test "an error is tied to the field" do
      doc = doc(&editable/1, id: "t", value: "x", label: "Title", on_save: "x", error: "Taken")
      assert Floki.attribute(doc, "input", "aria-describedby") == ["t-error"]
      assert text(doc, "#t-error") == "Taken"
    end
  end

  test "input gives a textarea its draft and its font" do
    doc = doc(fn assigns -> ~H|<.input type="textarea" name="a" draft="a-1" mono />| end)
    assert Floki.attribute(doc, "textarea", "data-lantern-draft") == ["a-1"]
    assert Floki.find(doc, ".lui-field[data-mono]") != []
  end

  describe "pagination variant=simple" do
    defp pager(page, total) do
      doc(&pagination/1,
        variant: "simple",
        meta: %{current_page: page, total_pages: total},
        patch_fn: &"/calls?page=#{&1.page}"
      )
    end

    test "says where you are, and an end is off but keeps the focus" do
      doc = pager(1, 5)
      assert text(doc, ".lui-pagination-count") == "Page 1 of 5"
      assert text(doc, "a[aria-disabled]") == "Previous"
      assert Floki.attribute(doc, "a:last-child", "href") == ["/calls?page=2"]
      assert text(pager(5, 5), "a[aria-disabled]") == "Next"
    end

    test "shows nothing for one page", do: assert(pager(1, 1) == [])
  end

  test "checkbox_group sends a list, also when none is on" do
    doc =
      doc(fn assigns ->
        ~H"""
        <.checkbox_group id="s" name="key[scopes]" value={[:read]} label="Scopes" errors={["Pick one"]}>
          <:checkbox value={:read} label="Read" description="See orders" />
          <:checkbox value={:write} label="Write" disabled />
        </.checkbox_group>
        """
      end)

    assert Floki.attribute(doc, "input", "name") == List.duplicate("key[scopes][]", 3)
    assert Floki.attribute(doc, "input[type=hidden]", "value") == [""]
    assert Floki.attribute(doc, "input[checked]", "value") == ["read"]
    assert Floki.attribute(doc, "input[disabled]", "value") == ["write"]
    assert text(doc, "legend") == "Scopes"
    assert Floki.attribute(doc, "fieldset", "aria-describedby") == ["s-error"]
  end

  test "input suggestions are a list that the field points to" do
    doc = doc(&input/1, name: "city", value: "", suggestions: ["Rome", "Turin"])
    assert Floki.attribute(doc, "input", "list") == Floki.attribute(doc, "datalist", "id")
    assert Floki.attribute(doc, "option", "value") == ["Rome", "Turin"]
    assert Floki.find(doc(&input/1, name: "a", value: ""), "datalist, [list]") == []
  end

  test "an alert without a title has its button on the line of the message" do
    line = doc(fn assigns -> ~H|<.alert>
  Lost.<:actions>Again</:actions>
</.alert>| end)
    assert text(line, ".lui-alert-line > .lui-alert-actions") == "Again"
    titled = doc(fn assigns -> ~H|<.alert title="Lost">
  x<:actions>Again</:actions>
</.alert>| end)
    assert Floki.find(titled, ".lui-alert-line") == []
    assert text(titled, ".lui-alert-actions") == "Again"
  end

  test "log_line shows a DateTime in the reader's zone, and a string as it is" do
    doc = doc(&log_line/1, at: ~U[2026-12-23 14:03:22Z], text: "x")
    assert Floki.attribute(doc, "time", "data-format") == ["time"]
    assert text(doc(&log_line/1, at: "+2s", text: "x"), "time") == "+2s"
  end

  describe "field_rows" do
    defp links(assigns) do
      ~H"""
      <.field_rows field={@form[:links]} label="Links" max={@max} disabled={@off}>
        <:row :let={link}><.input field={link[:url]} aria-label="Address" /></:row>
        <:empty>None yet.</:empty>
      </.field_rows>
      """
    end

    defp shop(urls, assigns \\ %{}) do
      links = urls |> Enum.with_index() |> Map.new(fn {url, n} -> {"#{n}", %{"url" => url}} end)
      form = to_form(%{"links" => links}, as: :shop)
      doc(&links/1, Map.merge(%{form: form, max: nil, off: false}, assigns))
    end

    test "with a field, its buttons are changes of the form" do
      doc = shop(["/a", "/b"])
      assert Floki.attribute(doc, ".lui-field-row .lui-input", "value") == ["/a", "/b"]
      add = "button[name='shop[links_sort][]']"
      assert Floki.attribute(doc, add, "value") == ["new"]
      # In the order of the page a new row is the last one.
      assert Floki.attribute(doc, "[name='shop[links_sort][]']", "value") == ["0", "1", "new"]
      drop = "button[name='shop[links_drop][]']"
      assert Floki.attribute(doc, drop, "value") == ["0", "1"]
      assert Floki.attribute(doc, drop, "aria-label") == ["Remove 1", "Remove 2"]
      # Without one, taking the last row away would send nothing.
      assert Floki.find(doc, "input[type=hidden][name='shop[links_drop][]']") != []
    end

    test "max, disabled and empty" do
      assert text(shop(["/a"], %{max: 2}), ".lui-field-rows-add") == "Add"
      assert Floki.find(shop(["/a"], %{max: 1}), ".lui-field-rows-add") == []
      assert Floki.find(shop(["/a"], %{off: true}), "button") == []
      assert text(shop([]), "p") == "None yet."
    end

    test "with rows it sends events" do
      doc =
        doc(fn assigns ->
          ~H"""
          <.field_rows rows={~w(a b)} label="To" on_add="add" on_remove="remove">
            <:row :let={email}>{email}</:row>
          </.field_rows>
          """
        end)

      assert Floki.attribute(doc, "button[phx-click=remove]", "phx-value-index") == ["0", "1"]
      assert Floki.find(doc, "button[phx-click=add]:not([name])") != []
    end
  end

  test "switch_row has the fields and the word at once, so nothing is lost while it is off" do
    doc =
      doc(fn assigns ->
        ~H"""
        <.switch_row name="open" checked={false} label="Monday" off="Closed">
          <.input name="from" value="09:00" />
        </.switch_row>
        """
      end)

    assert text(doc, ".lui-switch-row-off") == "Closed"
    assert Floki.attribute(doc, ".lui-switch-row-fields input", "value") == ["09:00"]
  end

  test "a locked sortable_item cannot move" do
    doc = doc(&sortable_item/1, id: "s", value: 7, label: "Step", inner_block: [])

    assert Floki.attribute(doc, "[data-part=item][draggable=true][tabindex='0']", "data-id") == [
             "7"
           ]

    locked =
      doc(&sortable_item/1, id: "s", value: 7, label: "Step", locked: true, inner_block: [])

    assert Floki.find(locked, "[data-part], [draggable], [tabindex]") == []
  end

  test "the buttons of a selection_bar are off while nothing is picked" do
    bar =
      &doc(fn assigns -> ~H|<.selection_bar count={@n} on_clear="c">x</.selection_bar>| end,
        n: &1
      )

    assert text(bar.(2), "[role=status]") == "2 selected"
    assert Floki.find(bar.(2), "fieldset[disabled]") == []
    assert Floki.find(bar.(0), "fieldset[disabled] button") != []
  end

  test "search puts neighbours with the same group below one heading" do
    doc =
      doc(fn assigns ->
        ~H"""
        <LanternUI.Agent.Search.search id="s" on_select="add" multiple limit={9}>
          <:result value="1">Recent</:result>
          <:result value="2" group="Yours">Invoices</:result>
          <:result value="3" group="Yours">Notes</:result>
          <:result value="4" group="Public">Web</:result>
        </LanternUI.Agent.Search.search>
        """
      end)

    assert Floki.attribute(doc, "[role=group]", "aria-label") == ["Yours", "Public"]
    assert Floki.attribute(doc, "[role=option]", "id") == ~w(s-0 s-1 s-2 s-3)
    assert length(Floki.find(doc, "[aria-label=Yours] [role=option]")) == 2
    assert Floki.attribute(doc, "[role=search]", "data-multiple") != []
  end

  describe "code_block" do
    defp code(assigns), do: doc(&LanternUI.Agent.CodeBlock.code_block/1, assigns)

    test "folds only what is long" do
      long = Enum.map_join(1..20, "\n", &"line #{&1}")
      assert text(code(code: long, open: false), "button[aria-expanded=false]") =~ "Show all"
      assert Floki.find(code(code: long), "button[aria-expanded]") == []
      assert Floki.find(code(code: "a", open: false), "button[aria-expanded]") == []
    end

    test "saves under its name, and can leave out the numbers" do
      doc = code(code: "a", filename: "a.ex", download: true, numbers: false)
      assert Floki.attribute(doc, "[data-download]", "data-download") == ["a.ex"]
      assert Floki.attribute(doc, "[data-download]", "aria-label") == ["Download"]
      assert Floki.attribute(doc, "figure", "data-plain") != []
      assert Floki.find(code(code: "a"), "[data-download], [data-plain]") == []
    end
  end

  test "avatar_group is one picture with a name, and counts the rest" do
    group =
      &doc(fn assigns -> ~H|<.avatar_group label="Ada and Tom" more={@n}>x</.avatar_group>| end,
        n: &1
      )

    assert Floki.attribute(group.(3), "[role=img]", "aria-label") == ["Ada and Tom"]
    assert text(group.(3), ".lui-avatar-more") == "+3"
    assert Floki.find(group.(0), ".lui-avatar-more") == []
  end

  test "a select takes a new aria-label from the server" do
    refute LanternUI.Shared.ignore_zag_attrs("select") |> inspect() =~ ~s("aria-label")
  end

  test "a nav_item has its own icon, a second line, a mark at the end and a badge with a color" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.nav_item label="Acme" description="Business" badge={3} badge_color="danger">
        <:leading><svg id="own" /></:leading>
        <:trailing>v</:trailing>
        <:action label="Unpin" icon="x-mark" />
      </.nav_item>
      """)

    doc = Floki.parse_fragment!(html)
    assert [_] = Floki.find(doc, ".lui-nav-row > button.lui-nav-item > .lui-nav-item-icon #own")

    assert [_] =
             Floki.find(doc, ".lui-nav-item-text > .lui-nav-item-label + .lui-nav-item-subtitle")

    assert [_] =
             Floki.find(doc, ".lui-nav-item-badge[data-color=danger] ~ .lui-nav-item-trailing")

    assert [_] = Floki.find(doc, ".lui-nav-action")
  end

  test "env_input: the field itself has no name, so its text is never sent" do
    doc =
      doc(fn assigns ->
        ~H|<.env_input id="env" name="env" label="Variables" known={["PORT"]} errors={["Too many."]} />|
      end)

    assert [field] = Floki.find(doc, "textarea#env")
    assert Floki.attribute(field, "name") == []
    assert Floki.attribute(field, "form") == [""]
    assert Floki.attribute(field, "aria-describedby") == ["env-error"]
    assert Floki.attribute(doc, "label", "for") == ["env"]
    assert Floki.attribute(doc, "[phx-hook=LanternEnvInput]", "data-known") == [~s(["PORT"])]
    assert Floki.attribute(doc, "[phx-hook=LanternEnvInput]", "data-name") == ["env"]
  end

  test "selection_bar sends its own events to phx-target" do
    doc =
      doc(fn assigns ->
        ~H|<.selection_bar count={2} on_clear="c" on_all="a" phx-target="3">x</.selection_bar>|
      end)

    assert Floki.attribute(doc, "button", "phx-target") == ["3", "3"]
  end

  test "a setting without on_change says what happened, and can be off" do
    doc =
      doc(fn assigns ->
        ~H"""
        <.setting label="A" error="Taken">1</.setting>
        <.setting label="B" saved="Kept">2</.setting>
        <.setting label="C" disabled disabled_reason="Owners only."><input /></.setting>
        <.setting label="D" disabled_reason="Owners only.">4</.setting>
        """
      end)

    assert [a, b, c, d] = Floki.find(doc, "div.lui-setting")
    assert text(a, ".lui-setting-status .lui-error") == "Taken"
    assert text(b, ".lui-setting-status") == "Kept"
    assert [_] = Floki.find(c, "fieldset.lui-setting-value[disabled] input")
    assert length(Floki.find(c, "input")) == 1
    assert text(c, ".lui-setting-text p") == "Owners only."
    assert Floki.find(d, "p, fieldset, .lui-setting-status") == []
  end

  test "field_rows takes nil rows, and has no button that does nothing" do
    doc = doc(fn assigns -> ~H|<.field_rows rows={nil} label="To">
  <:row>x</:row>
</.field_rows>| end)
    assert Floki.find(doc, ".lui-field-row, button") == []

    doc =
      doc(fn assigns -> ~H|<.field_rows rows={["a"]} label="To">
  <:row>x</:row>
</.field_rows>| end)

    assert length(Floki.find(doc, ".lui-field-row")) == 1
    assert Floki.find(doc, "button") == []

    doc =
      doc(fn assigns ->
        ~H|<.field_rows rows={["a"]} label="To" on_add="a" on_remove="r" disabled>
  <:row>x</:row>
</.field_rows>|
      end)

    assert Floki.find(doc, "button") == []
  end

  test "secret_dialog has its title, and on_close can be an event" do
    doc =
      doc(fn assigns ->
        ~H|<.secret_dialog id="s" title="Your codes" on_close="saved">Once.</.secret_dialog>|
      end)

    assert text(doc, "h2") == "Your codes"
    assert Floki.attribute(doc, "#s", "data-on-close") == [~s([["push",{"event":"saved"}]])]

    doc =
      doc(fn assigns ->
        ~H|<.secret_dialog id="s" title="T" on_close={JS.hide(to: "#x")}>Once.</.secret_dialog>|
      end)

    assert [js] = Floki.attribute(doc, "#s", "data-on-close")
    assert js =~ "hide"
  end

  test "prose has two sizes" do
    doc =
      doc(fn assigns ->
        ~H|<.prose>a</.prose><.prose size="sm">b</.prose><.prose size={nil}>c</.prose>|
      end)

    assert Floki.attribute(doc, ".lui-prose", "data-size") == ["md", "sm", "md"]
  end

  test "prose: steps on a line stay a list, with the numbers of the list" do
    css = File.read!("assets/css/lantern_ui.css")
    # `none` would take the list away from VoiceOver in Safari.
    assert css =~ ~r/:where\(ol\[data-steps\]\) \{[^}]*list-style-type: "";/
    assert css =~ ~r/ol\[data-steps\] > li::before \{[^}]*content: counter\(list-item\);/
    assert css =~ ~r/ol\[data-steps\] > li \{[^}]*padding-inline-start: 2.9em;/

    assert css =~
             ~r/ol\[data-steps\] > li:not\(:last-child\)::after \{[^}]*border-inline-start: 1px/
  end

  test "prose code shows >= as two characters, and a table's header stands out" do
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/\.lui-prose :where\(code, kbd\) \{[^}]*font-variant-ligatures: none;/
    assert css =~ ~r/\.lui-prose :where\(th\) \{ font-weight: var\(--lui-weight-strong, 600\);/
  end

  test "suggestions that are still empty have an id for later" do
    doc = doc(fn assigns -> ~H|<.input name="city" suggestions={[]} />| end)
    assert [id] = Floki.attribute(doc, "datalist", "id")
    assert id != "-suggestions"
    assert Floki.attribute(doc, "input", "list") == [id]
  end

  test "a line with a switch, and move_buttons, take HTML attributes" do
    doc =
      doc(fn assigns ->
        ~H"""
        <.switch_row label="Mon" data-x="1">x</.switch_row>
        <.move_buttons label="A" data-x="2" />
        """
      end)

    assert Floki.attribute(doc, "[data-x]", "data-x") == ["1", "2"]
  end

  test "open and close are open_dialog and close_dialog" do
    assert LanternUI.open("m") == LanternUI.open_dialog("m")
    assert LanternUI.close(JS.push("x"), "m") == LanternUI.close_dialog(JS.push("x"), "m")
    socket = %Phoenix.LiveView.Socket{}
    assert LanternUI.open(socket, "m") == LanternUI.open_dialog(socket, "m")
  end
end
