defmodule LanternUI.TableTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Table
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  alias LanternUI.Components.Table

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_document!()

  test "is a table in a frame, with a header for each column and a cell for each value" do
    assigns = %{}

    doc =
      parse(~H"""
      <.table id="orders" class="wide">
        <.table_head id="head" class="dark">
          <:col>Name</:col>
          <:col numeric class="total">Total</:col>
          <th>Own</th>
        </.table_head>
        <.table_body id="body" class="striped">
          <.table_row id="ada" class="new" phx-click="open">
            <:cell>Ada</:cell>
            <:cell numeric class="total">$42</:cell>
            <td>Own cell</td>
          </.table_row>
        </.table_body>
      </.table>
      """)

    assert Floki.attribute(doc, "#orders", "class") == ["lui-table-wrap wide"]

    assert Floki.attribute(doc, "#orders > table.lui-table > thead#head", "class") == [
             "lui-thead dark"
           ]

    assert Floki.attribute(doc, "#orders > table > tbody#body", "class") == ["lui-tbody striped"]
    assert Floki.attribute(doc, "#head th.lui-th", "scope") == ["col", "col"]
    assert Floki.attribute(doc, "#head th", "class") == ["lui-th", "lui-th lui-th-num total"]
    assert Floki.attribute(doc, "#ada", "class") == ["lui-tr new"]
    assert Floki.attribute(doc, "#ada", "phx-click") == ["open"]
    assert Floki.attribute(doc, "#ada td", "class") == ["lui-td", "lui-td lui-td-num total"]

    assert doc |> Floki.find("#ada td") |> Enum.map(&(&1 |> Floki.text() |> String.trim())) ==
             ["Ada", "$42", "Own cell"]
  end

  test "align is on the frame" do
    assigns = %{}
    doc = parse(~H|<.table id="top" align="top">
  <.table_body></.table_body>
</.table>|)
    assert Floki.attribute(doc, "#top", "data-align") == ["top"]
  end

  test "flush is on the frame, and not there without it" do
    assigns = %{}

    doc =
      parse(~H"""
      <.table id="plain" flush={nil}>
        <.table_body></.table_body>
      </.table>
      <.table id="flush" flush>
        <.table_body></.table_body>
      </.table>
      """)

    assert Floki.attribute(doc, "#plain", "data-flush") == []
    assert Floki.attribute(doc, "#flush", "data-flush") != []
  end

  test "stacks when it is narrow, unless it says scroll or is sticky" do
    narrow = fn assigns ->
      doc =
        parse(~H"""
        <.table id="t" {@attrs}>
          <.table_body></.table_body>
        </.table>
        """)

      Floki.attribute(doc, "#t", "data-narrow")
    end

    assert narrow.(%{attrs: %{}}) == ["stack"]
    assert narrow.(%{attrs: %{narrow: nil}}) == ["stack"]
    assert narrow.(%{attrs: %{narrow: "scroll"}}) == ["scroll"]
    assert narrow.(%{attrs: %{sticky: true}}) == ["scroll"]
    assert narrow.(%{attrs: %{sticky: true, narrow: "stack"}}) == ["stack"]
  end

  test "a row says what a stacked one needs: its main cell, labels, actions and what to leave out" do
    assigns = %{}

    doc =
      parse(~H"""
      <.table>
        <.table_head>
          <:col>Host</:col><:col hide_below="sm">Address</:col>
        </.table_head>
        <.table_body>
          <.table_row id="first">
            <:cell>Frankfurt</:cell>
            <:cell numeric label="Load">18%</:cell>
            <:cell hide_below="sm">10.0.0.4</:cell>
            <:cell actions>Edit</:cell>
          </.table_row>
          <.table_row id="second">
            <:cell>42</:cell>
            <:cell main>Frankfurt</:cell>
          </.table_row>
        </.table_body>
      </.table>
      """)

    text = fn selector ->
      doc |> Floki.find(selector) |> Enum.map(&String.trim(Floki.text(&1)))
    end

    assert text.("#first [data-main]") == ["Frankfurt"]
    assert text.("#first [data-label=Load]") == ["18%"]
    assert text.("[data-hide-below=sm]") == ["Address", "10.0.0.4"]
    assert text.("#first [data-actions]") == ["Edit"]
    assert text.("#second [data-main]") == ["Frankfurt"]
  end

  # CSS that makes blocks of rows takes their meaning away from a screen reader.
  test "every part of the table says its role" do
    assigns = %{}

    doc =
      parse(~H"""
      <.table>
        <.table_head>
          <:col>Name</:col>
        </.table_head>
        <.table_body>
          <:empty>Nobody</:empty>
          <.table_row>
            <:cell>Ada</:cell>
          </.table_row>
          <.table_placeholder_row colspan={1} label="Add" />
        </.table_body>
      </.table>
      """)

    for {tag, role} <- [
          table: "table",
          thead: "rowgroup",
          tbody: "rowgroup",
          tr: "row",
          th: "columnheader",
          td: "cell"
        ] do
      assert [_ | _] = found = Floki.find(doc, to_string(tag))
      assert Enum.uniq(Floki.attribute(found, "role")) == [role], "#{tag}"
      assert length(Floki.attribute(found, "role")) == length(found), "#{tag}"
    end
  end

  test "selected tints one row" do
    assigns = %{}

    doc =
      parse(~H"""
      <.table_row :for={selected <- [true, false, nil]} selected={selected}>
        <:cell>x</:cell>
      </.table_row>
      """)

    assert Floki.attribute(doc, "tr", "class") == ["lui-tr lui-tr-selected", "lui-tr", "lui-tr"]
  end

  test "a title or a cell to press says whether it is chosen" do
    assigns = %{}

    doc =
      parse(~H"""
      <.table sticky aria-busy="true">
        <.table_head>
          <:col>Day</:col>
          <:col patch="/?col=am" selected>Morning</:col>
          <:col on_click="col">Evening</:col>
        </.table_head>
        <.table_body>
          <.table_row depth={2} patch={nil}>
            <:cell>Friday</:cell>
            <:cell on_click="pick" selected>Free</:cell>
            <:cell on_click="pick" truncate>Taken</:cell>
            <:cell patch="/?cell=1" colspan={3}>Open</:cell>
            <:cell on_click={nil}>Closed</:cell>
          </.table_row>
        </.table_body>
      </.table>
      """)

    assert Floki.attribute(doc, "div.lui-table-sticky", "aria-busy") == ["true"]

    assert Floki.attribute(doc, "th.lui-td-selected a[data-phx-link=patch]", "href") == [
             "/?col=am"
           ]

    assert Floki.attribute(doc, "th a", "aria-current") == ["true"]
    assert Floki.attribute(doc, "th button[type=button]", "aria-pressed") == ["false"]
    assert Floki.attribute(doc, "td button", "aria-pressed") == ["true", "false"]
    assert doc |> Floki.find("td.lui-td-selected") |> Floki.text() |> String.trim() == "Free"
    assert Floki.attribute(doc, "td[colspan='3'] a", "aria-current") == []
    assert Floki.attribute(doc, "td:first-child > .lui-tree-cell", "style") == ["--lui-depth: 2"]
    assert [closed] = Floki.find(doc, "td:last-child")
    assert Floki.find(closed, "button, a") == []
  end

  describe "table_placeholder_row" do
    test "is one button across the table, named by its text" do
      assigns = %{}

      doc =
        parse(~H"""
        <.table_placeholder_row colspan={2} label="Add item" kbd="A" phx-click="add" class="last" />
        """)

      assert Floki.attribute(doc, "tr", "class") == ["lui-tr lui-tr-placeholder last"]
      assert Floki.attribute(doc, "tr > td", "colspan") == ["2"]
      assert Floki.attribute(doc, "td > button", "phx-click") == ["add"]
      # In a form it must not be the submit button.
      assert Floki.attribute(doc, "td > button", "type") == ["button"]
      assert Floki.attribute(doc, "td > button", "aria-label") == []
      assert doc |> Floki.find("button") |> Floki.text() =~ "Add item"
      assert Floki.attribute(doc, "button > kbd", "aria-hidden") == ["true"]
      assert [_] = Floki.find(doc, "button > .lui-icon")
    end

    # It used to bind the key on the window, so typing the letter in any input added a row.
    test "kbd shows the shortcut and does not bind it" do
      html =
        render_component(&table_placeholder_row/1, label: "Add", kbd: "A", "phx-click": "add")

      refute html =~ "phx-window-keydown"
      refute html =~ "phx-key"
    end

    test "with navigate, patch or href it is a link, and nil is the default icon" do
      for {attr, kind} <- [navigate: ["redirect"], patch: ["patch"], href: []] do
        attrs = [{:label, "Add"}, {:icon, nil}, {attr, "/new"}]
        doc = render_component(&table_placeholder_row/1, attrs) |> Floki.parse_document!()

        assert Floki.attribute(doc, "a", "href") == ["/new"]
        assert Floki.attribute(doc, "a", "data-phx-link") == kind
        assert Floki.attribute(doc, "a", "type") == []
        assert Floki.find(doc, "button") == []
        assert [_] = Floki.find(doc, ".lui-icon")
      end
    end
  end

  for {name, %{attrs: attrs, slots: slots}} <- Table.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global do
    test "#{name} renders with #{attr}={nil}" do
      slots =
        for name <- unquote(Enum.map(slots, & &1.name)),
            do: {name, [%{__slot__: name, inner_block: fn _, _ -> "text" end}]}

      assigns = Map.new([{:label, "text"}, {unquote(attr), nil} | slots])

      assigns =
        if unquote(name) == :table_placeholder_row, do: assigns, else: Map.delete(assigns, :label)

      assert render_component(&(Table.unquote(name) / 1), assigns) =~ "text"
    end
  end
end
