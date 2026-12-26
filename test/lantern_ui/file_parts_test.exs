defmodule LanternUI.FilePartsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  use LanternUI

  alias LanternUI.FlowLayout
  alias Phoenix.LiveView.{UploadConfig, UploadEntry}

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  defp text(doc, selector),
    do: doc |> Floki.find(selector) |> Floki.text(sep: " ") |> String.split() |> Enum.join(" ")

  defp upload(entries, errors \\ []),
    do: %UploadConfig{
      name: :files,
      ref: "up",
      accept: :any,
      max_entries: 3,
      entries: entries,
      errors: errors
    }

  defp entry(ref, opts),
    do:
      struct!(
        UploadEntry,
        [ref: ref, upload_ref: "up", client_name: "#{ref}.pdf", client_size: 2_000_000] ++ opts
      )

  describe "upload_rows" do
    test "a file on its way fills a ring and can be stopped" do
      assigns = %{upload: upload([entry("a", progress: 34)])}
      doc = parse(~H|<table><.upload_rows upload={@upload} on_cancel="cancel" /></table>|)

      assert Floki.attribute(doc, "tr", "id") == ["up-a-row"]
      assert Floki.attribute(doc, "[role=progressbar]", "aria-valuenow") == ["34"]
      assert text(doc, "tr .lui-help") == "34% of 2 MB"
      assert Floki.attribute(doc, "button", "aria-label") == ["Stop a.pdf"]
      assert Floki.attribute(doc, "button", "phx-click") == ["cancel"]
      assert Floki.attribute(doc, "button", "phx-value-ref") == ["a"]
      assert Floki.attribute(doc, "td", "colspan") == ["100"]
    end

    test "one that broke off says why, and can be tried again" do
      broken = [{"a", :external_client_failure}, {"b", :too_large}]
      assigns = %{upload: upload([entry("a", progress: 62), entry("b", [])], broken)}

      doc =
        parse(~H"""
        <table>
          <.upload_rows
            upload={@upload}
            on_cancel="cancel"
            offset={1}
            error_text={&if(&1 == :too_large, do: "Under 1 MB, please.")}
          />
        </table>
        """)

      assert Floki.attribute(doc, "button", "aria-label") == [
               "Try a.pdf again",
               "Remove a.pdf",
               "Remove b.pdf"
             ]

      assert [_] = Floki.attribute(doc, "button", "data-retry")
      assert text(doc, "#up-b-row .lui-error") == "Under 1 MB, please."
      assert text(doc, "#up-a-row .lui-error") == "The upload failed."
      assert Floki.attribute(doc, "#up-a-row td", "colspan") == ["1", "100"]
      assert Floki.attribute(doc, "[role=progressbar]", "aria-valuenow") == ["62", "0"]
    end

    test "file_upload leaves its own list out, and still says how far it is" do
      assigns = %{upload: upload([entry("a", done?: true, progress: 100)]), list: false}

      doc =
        parse(
          ~H|<.file_upload upload={@upload} on_cancel="c" variant="wrap" list={@list}>x</.file_upload>|
        )

      assert Floki.find(doc, "li") == []
      assert text(doc, "[role=status]") == "1 of 1 files uploaded."

      assigns = %{assigns | list: nil}

      doc =
        parse(
          ~H|<.file_upload upload={@upload} on_cancel="c" variant="wrap" list={@list}>x</.file_upload>|
        )

      assert length(Floki.find(doc, "li")) == 1
    end
  end

  describe "a row that just arrived" do
    test "is marked in a table" do
      assigns = %{}

      doc =
        parse(~H"""
        <table>
          <.table_row arrived>
            <:cell>New</:cell>
          </.table_row>
          <.table_row>
            <:cell>Old</:cell>
          </.table_row>
        </table>
        """)

      assert text(doc, ".lui-tr-arrived") == "New"
    end

    test "and in a data_table, below rows of the caller's own" do
      assigns = %{rows: [%{id: 1, name: "New"}, %{id: 2, name: "Old"}], first?: true}

      table = fn assigns ->
        parse(~H"""
        <.data_table
          id="files"
          rows={@rows}
          meta={%{params: %{}, flop: %{}, page_size: 10, total_count: length(@rows)}}
          path="/files"
          row_arrived={&(&1.id == 1)}
        >
          <:first_rows :if={@first?}>
            <tr id="mine">
              <td>On its way</td>
            </tr>
          </:first_rows>
          <:col :let={row} label="Name">{row.name}</:col>
        </.data_table>
        """)
      end

      doc = table.(assigns)
      assert text(doc, ".lui-tr-arrived") == "New"
      assert text(doc, "tbody") == "On its way New Old"

      assert text(table.(%{assigns | rows: []}), ".lui-dt-empty") == ""

      assert text(table.(%{assigns | rows: [], first?: false}), ".lui-dt-empty") =~
               "Nothing here yet"
    end
  end

  describe "names above the columns of a flow_canvas" do
    @nodes [
      %{id: "docs", label: "docs", column: "Repositories"},
      %{id: "pg", label: "main", column: "Databases"},
      %{"id" => "web", "label" => "web", "column" => "Repositories"}
    ]

    defp canvas(nodes, direction \\ "right") do
      assigns = %{nodes: nodes, direction: direction}

      doc =
        parse(~H"""
        <.flow_canvas
          id="f"
          label="F"
          nodes={@nodes}
          edges={[%{source: "pg", target: "web"}]}
          direction={@direction}
        />
        """)

      place = fn node ->
        [style] = Floki.attribute([node], "style")
        [_, x, y] = Regex.run(~r/--x:(-?\d+);--y:(-?\d+)/, style)
        {String.to_integer(x), String.to_integer(y)}
      end

      {for(
         p <- Floki.find(doc, ".lui-flow-column"),
         do: {p |> Floki.text() |> String.trim(), place.(p)}
       ),
       Map.new(
         Floki.find(doc, ".lui-flow-node"),
         &{&1 |> List.wrap() |> Floki.attribute("data-node") |> hd(), place.(&1)}
       )}
    end

    test "boxes stand in the column they name, also against their lines or without any" do
      {names, boxes} = canvas(@nodes)
      assert [{"Repositories", {x1, y}}, {"Databases", {x2, y}}] = names
      assert {x1, x1, x2} == {elem(boxes["docs"], 0), elem(boxes["web"], 0), elem(boxes["pg"], 0)}
      assert x2 > x1
      assert boxes["docs"] != boxes["web"]
      assert y < boxes |> Map.values() |> Enum.map(&elem(&1, 1)) |> Enum.min()
    end

    test "with lines that go down they stand above their row" do
      {[{_, {_, y1}}, {_, {_, y2}}], boxes} = canvas(@nodes, "down")
      assert {y1 + 28, y2 + 28} == {elem(boxes["docs"], 1), elem(boxes["pg"], 1)}
    end

    test "the name stays when one box of the column was moved" do
      nodes =
        for {id, x} <- [{"a", 40}, {"b", 40}, {"c", 900}],
            do: %{id: id, label: id, x: x, y: 0, column: "Apps"}

      assert {[{"Apps", {40, -28}}], _boxes} = canvas(nodes)
    end

    test "without names nothing changes" do
      assert {[], _boxes} = canvas(for node <- @nodes, do: Map.drop(node, [:column, "column"]))
      box = %{id: "a", x: nil, y: nil, w: 10, h: 10}
      assert [%{x: 0, y: 0}] = FlowLayout.place([box], [])
    end
  end

  test "radio: a picture above each label" do
    assigns = %{}

    doc =
      parse(~H"""
      <.radio name="layout" value="grid" variant="pictures" label="Layout">
        <:radio value="list" label="List"><img src="/list.svg" alt="" /></:radio>
        <:radio value="grid" label="Grid"><img src="/grid.svg" alt="" /></:radio>
      </.radio>
      """)

    assert Floki.attribute(doc, "fieldset", "data-variant") == ["pictures"]
    assert Floki.attribute(doc, "label > img:last-child", "src") == ["/list.svg", "/grid.svg"]
    assert Floki.attribute(doc, "input[checked]", "value") == ["grid"]
  end
end
