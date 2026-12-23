defmodule LanternUI.Agent.FilterTableTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.FilterTable

  @rows [
    %{id: 1, name: "Print", status: "todo"},
    %{id: 2, name: "Taste", status: :todo},
    %{id: 3, name: "Order", status: "done"}
  ]

  defp table(value, count \\ nil) do
    assigns = %{__changed__: nil, rows: @rows, value: value, count: count}

    ~H"""
    <FilterTable.filter_table
      id={nil}
      label="Tasks"
      rows={@rows}
      value={@value}
      on_change="filter"
      class={nil}
    >
      <:filter value="todo" color="warning" count={@count}>To do</:filter>
      <:filter value="done" color={3} count={nil}>Done</:filter>
      <:col :let={task} label="Task" width={nil}>{task.name}</:col>
      <:col label="Status" />
    </FilterTable.filter_table>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp words(html), do: html |> Floki.text() |> String.split() |> Enum.join(" ")

  defp hidden(html),
    do:
      html
      |> Floki.find("[role=row][data-hidden]")
      |> Floki.attribute("id")
      |> Enum.map(&String.last/1)

  defp pressed(html), do: html |> Floki.find(~s(button[aria-pressed="true"])) |> words()

  test "a chip leaves only its rows; all rows without one" do
    assert hidden(table("todo")) == ["3"]
    assert hidden(table("done")) == ["1", "2"]
    assert pressed(table("todo")) == "To do 2"

    for value <- [nil, ""] do
      assert hidden(table(value)) == []
      assert pressed(table(value)) == "All 3"
    end
  end

  test "chips send their status, and All an empty one" do
    assert table(nil) |> Floki.find("button") |> Floki.attribute("phx-value-status") ==
             ["", "todo", "done"]
  end

  test "counts come from the rows, unless a filter has one" do
    assert table(nil) |> Floki.find("button") |> Enum.map(&words([&1])) ==
             ["All 3", "To do 2", "Done 1"]

    assert table(nil, 40) |> Floki.find("button") |> Enum.map(&words([&1])) ==
             ["All 41", "To do 40", "Done 1"]
  end

  test "a column without content is the status, in the color of its filter" do
    tags = Floki.find(table(nil), ".lui-agent-tags > span")
    assert Enum.map(tags, &words([&1])) == ["To do", "To do", "Done"]
    assert Floki.attribute(tags, "data-color") == ["warning", "warning", "3"]
  end

  test "a status without a filter shows as it is" do
    assigns = %{__changed__: nil}

    html =
      ~H"""
      <FilterTable.filter_table label="T" rows={[%{id: 1, status: "lost"}]} on_change="f">
        <:filter value="todo">To do</:filter>
        <:col label="Status" />
      </FilterTable.filter_table>
      """
      |> rendered_to_string()

    assert html =~ "lost"
  end

  test "says so when no row shows" do
    empty = fn html -> html |> Floki.find(".lui-empty") |> words() end
    assert empty.(table("todo")) == ""
    assert empty.(table("gone")) == "Nothing here yet"

    assigns = %{__changed__: nil}

    html =
      ~H"""
      <FilterTable.filter_table label="T" rows={[]} on_change="f">
        <:filter value="todo">To do</:filter>
        <:col label="Status" />
        <:empty>No tasks</:empty>
      </FilterTable.filter_table>
      """
      |> rendered_to_string()

    assert html =~ "No tasks"
    refute html =~ "Nothing here yet"
  end

  test "two without an id have ids of their own" do
    ids = Floki.attribute(table(nil) ++ table(nil), "[id]", "id")
    assert length(ids) == 8
    assert ids == Enum.uniq(ids)
  end
end
