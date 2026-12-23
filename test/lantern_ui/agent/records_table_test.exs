defmodule LanternUI.Agent.RecordsTableTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.RecordsTable

  @rows [%{id: 1, name: "Aurora", rivals: "Kumo"}, %{id: 2, name: "Boreal", rivals: nil}]

  defp table(changes \\ []) do
    assigns =
      Enum.into(changes, %{
        __changed__: nil,
        rows: @rows,
        sort_by: nil,
        sort_dir: nil,
        selected: nil,
        on_select: "select",
        pending: nil
      })

    ~H"""
    <RecordsTable.records_table
      id="r"
      label="companies"
      rows={@rows}
      sort_by={@sort_by}
      sort_dir={@sort_dir}
      on_sort="sort"
      selected={@selected}
      on_select={@on_select}
    >
      <:col :let={c} label="Company" key="name" sortable>{c.name}</:col>
      <:col :let={c} label="Rivals" key="rivals" pending={@pending}>{c.rivals}</:col>
      <:menu key="rivals">
        <RecordsTable.records_setting label="Model">Fable</RecordsTable.records_setting>
        <RecordsTable.records_action icon="trash" phx-click="hide">Hide</RecordsTable.records_action>
      </:menu>
      <:foot key="rivals">1 filled</:foot>
      <:new_col icon="document" on_click="add">File</:new_col>
    </RecordsTable.records_table>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp words(html, selector),
    do: html |> Floki.find(selector) |> Floki.text() |> String.split() |> Enum.join(" ")

  test "the arrow turns the direction around, and starts with up" do
    for {by, dir, next, sort} <- [
          {nil, nil, "asc", []},
          {"name", "asc", "desc", ["ascending"]},
          {"name", nil, "desc", ["ascending"]},
          {"name", "desc", "asc", ["descending"]}
        ] do
      html = table(sort_by: by, sort_dir: dir)
      arrow = Floki.find(html, ".lui-agent-records-sort")
      assert Floki.attribute(arrow, "phx-value-by") == ["name"]
      assert Floki.attribute(arrow, "phx-value-dir") == [next]
      assert Floki.attribute(html, "th[aria-sort]", "aria-sort") == sort
    end
  end

  test "the box in the heading: none, some and all rows" do
    for {selected, all, some, checked} <- [
          {[], "true", 0, 0},
          {["1"], "true", 1, 0},
          {[1, 2], "false", 0, 1},
          {[99], "true", 0, 0}
        ] do
      box = Floki.find(table(selected: selected), "thead input")
      assert Floki.attribute(box, "phx-value-all") == [all]
      assert length(Floki.find(box, "[data-some]")) == some
      assert length(Floki.find(box, "[checked]")) == checked
    end
  end

  test "a row's box is named after the row and sends its id" do
    box = Floki.find(table(selected: [2]), "tbody input")
    assert Floki.attribute(box, "aria-label") == ["Select Aurora", "Select Boreal"]
    assert Floki.attribute(box, "phx-value-id") == ["1", "2"]
    assert box |> Floki.find("[checked]") |> Floki.attribute("phx-value-id") == ["2"]
    assert Floki.find(table(on_select: nil), "th input") == []
  end

  test "a pending cell says so, and screen readers hear it once" do
    html = table(pending: &(&1.id == 1))
    assert words(html, "tbody tr:first-child td:nth-of-type(1)") == "Calculating…"
    refute words(html, "tbody") =~ "Kumo"
    assert words(html, "[role=status]") == "Calculating Rivals"
    assert words(table(), "[role=status]") == ""
  end

  test "the menu, the calculation and the new column are where their key says" do
    html = table()
    assert words(html, "#r-rivals-menu") =~ "Model Fable"
    assert Floki.find(html, "#r-name-menu") == []

    assert html |> Floki.find("tfoot td") |> Enum.map(&(Floki.text(&1) |> String.trim())) == [
             "",
             "1 filled",
             ""
           ]

    assert Floki.attribute(html, "[data-new]", "phx-click") == ["add"]
  end

  test "optional attributes accept nil, and no rows are not all rows" do
    assigns = %{__changed__: nil}

    html =
      ~H"""
      <RecordsTable.records_table
        id={nil}
        label="companies"
        rows={[]}
        sort_by={nil}
        sort_dir={nil}
        on_sort={nil}
        selected={nil}
        on_select="select"
        fill={nil}
        class={nil}
      >
        <:col label="Company" key={nil} icon={nil} width={nil} sortable={nil} pending={nil}>x</:col>
      </RecordsTable.records_table>
      <RecordsTable.tags tags={nil} class={nil} />
      <RecordsTable.records_action icon={nil} class={nil}>Go</RecordsTable.records_action>
      <RecordsTable.records_setting label="A" class={nil}>B</RecordsTable.records_setting>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(html, "thead input", "phx-value-all") == ["true"]
    assert Floki.find(html, "thead input[checked]") == []
  end

  test "tags: names, and names with a color" do
    assigns = %{__changed__: nil}

    html =
      ~H|<RecordsTable.tags tags={["Local", {"Gelato", 3}]} />|
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(html, "[title]", "title") == ["Local, Gelato"]
    assert Floki.attribute(html, "span > span", "data-color") == ["3"]
  end

  test "in a form nothing in it submits" do
    buttons = Floki.find(table(), "button")
    assert length(buttons) > 5
    assert Enum.uniq(Floki.attribute(buttons, "type")) == ["button"]
    assert length(Floki.attribute(buttons, "type")) == length(buttons)
  end

  test "a column without a key sorts by its label" do
    assigns = %{__changed__: nil}

    html =
      ~H"""
      <RecordsTable.records_table label="c" rows={[]} on_sort="sort" sort_by="Company">
        <:col label="Company" sortable>x</:col>
      </RecordsTable.records_table>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(html, ".lui-agent-records-sort", "phx-value-by") == ["Company"]
    assert Floki.attribute(html, "th[aria-sort]", "aria-sort") == ["ascending"]
  end

  test "says so when there are no rows, and calculates nothing" do
    assert words(table(), ".lui-empty") == ""
    assert words(table(rows: []), ".lui-empty") == "Nothing here yet"
    assert Floki.find(table(rows: []), "tfoot") == []
  end

  test "an id of a row never meets one of the table" do
    rows = for id <- ~w(options new rivals-menu), do: %{id: id, name: id, rivals: nil}
    ids = table(rows: rows) |> Floki.attribute("[id]", "id")
    assert ids == Enum.uniq(ids)
  end

  test "two without an id have ids of their own" do
    assigns = %{__changed__: nil}

    ids =
      ~H"""
      <RecordsTable.records_table :for={_ <- 1..2} label="c" rows={[%{id: 1, name: "A"}]}>
        <:col label="Company" key="name">x</:col>
        <:menu key="name">x</:menu>
        <:new_col on_click="add">File</:new_col>
      </RecordsTable.records_table>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.attribute("[id]", "id")

    assert length(ids) >= 16
    assert ids == Enum.uniq(ids)
  end
end
