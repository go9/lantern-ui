defmodule LanternUI.AppPartsTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest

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
            {"full", "Dec 23, 2024, 3:41:07 PM"}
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
            <:action><button>Delete</button></:action>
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
end
