defmodule LanternUI.Agent.DiffTableTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.DiffTable

  @rows [
    %{id: 1, name: "Rocky Road", change: "removed"},
    %{id: 2, name: "Mint", change: nil},
    %{id: 3, name: "Lemon"},
    %{id: 4, name: "Pistachio", change: :added}
  ]

  defp diff(changes \\ []) do
    assigns =
      Enum.into(changes, %{
        __changed__: nil,
        rows: @rows,
        excluded: [],
        on_toggle: "toggle",
        applied: false
      })

    ~H"""
    <DiffTable.diff_table
      id="d"
      title="Menu"
      rows={@rows}
      excluded={@excluded}
      on_toggle={@on_toggle}
      applied={@applied}
    >
      <:col :let={row} label="Flavor">{row.name}</:col>
      <:col :let={row} label="Id">{row.id}</:col>
      <:actions><button>Apply</button></:actions>
    </DiffTable.diff_table>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp text(html, selector),
    do: html |> Floki.find(selector) |> Floki.text() |> String.split() |> Enum.join(" ")

  test "a changed row says how it changed, in color and in words" do
    html = diff()
    assert text(html, "#d-title") == "Menu"
    assert Floki.attribute(html, "[role=table]", "aria-labelledby") == ["d-title"]
    assert text(html, "#d-row-1-name") == "Removed Rocky Road"
    assert text(html, "#d-row-4-name") == "Added Pistachio"
    assert text(html, "#d-row-2-name") == "Mint"
    assert Floki.attribute(html, "[role=row]", "data-change") == ["removed", "added"]
    assert text(html, ".lui-agent-diff-summary") == "1 removal · 1 addition"
  end

  test "only changed rows have a checkbox, named after the row, that sends the id" do
    boxes = Floki.find(diff(excluded: [1]), "input")
    assert Floki.attribute(boxes, "phx-value-id") == ["1", "4"]
    assert Floki.attribute(boxes, "aria-labelledby") == ["d-row-1-name", "d-row-4-name"]
    assert [first, last] = boxes
    assert Floki.attribute(first, "checked") == []
    assert Floki.attribute(last, "checked") != []
  end

  test "a change that is out is not counted, as text or as number id" do
    for excluded <- [[1], ["1"]] do
      html = diff(excluded: excluded)
      assert text(html, ".lui-agent-diff-summary") == "0 removals · 1 addition"
      assert html |> Floki.find("#d-row-1[data-excluded]") |> length() == 1
    end
  end

  test "without on_toggle there is nothing to toggle" do
    assert Floki.find(diff(on_toggle: nil), "input") == []
  end

  test "applied: says how many once, without buttons, and nothing toggles any more" do
    html = diff(applied: true, excluded: [4])
    assert text(html, "[role=status]") == "1 edit applied"
    assert Floki.find(html, "button, .lui-agent-diff-summary") == []
    assert length(Floki.find(html, "input[disabled]")) == 2
  end

  test "every optional attribute accepts nil" do
    assigns = %{__changed__: nil, rows: @rows}

    html =
      ~H"""
      <DiffTable.diff_table
        id={nil}
        title="Menu"
        description={nil}
        rows={@rows}
        excluded={nil}
        on_toggle={nil}
        applied={nil}
        class={nil}
      >
        <:col :let={row} label="Flavor" width={nil}>{row.name}</:col>
      </DiffTable.diff_table>
      """
      |> rendered_to_string()

    assert html =~ "1 removal · 1 addition"
  end

  test "a change it does not know is an error, never a removal" do
    for change <- [:changed, "deleted"] do
      assert_raise ArgumentError, ~r/`change` of the row 7 .* got: #{inspect(change)}/, fn ->
        diff(rows: [%{id: 7, name: "Mint", change: change}])
      end
    end
  end

  test "an id of a row never meets one of the table" do
    ids = diff(rows: [%{id: "title", name: "Mint"}]) |> Floki.attribute("[id]", "id")
    assert ids == Enum.uniq(ids)
  end

  test "two without an id have ids of their own" do
    assigns = %{__changed__: nil}

    ids =
      ~H"""
      <DiffTable.diff_table :for={_ <- 1..2} title="Menu" rows={[%{id: 1, change: "added"}]}>
        <:col label="Flavor">Mint</:col>
      </DiffTable.diff_table>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.attribute("[id]", "id")

    assert length(ids) == 8
    assert ids == Enum.uniq(ids)
  end
end
