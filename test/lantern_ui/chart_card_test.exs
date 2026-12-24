defmodule LanternUI.ChartCardTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import ExUnit.CaptureLog
  import LanternUI.Charts
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  defp text(doc, name),
    do: doc |> Floki.find(".lui-chart-card__#{name}") |> Floki.text() |> String.trim()

  test "a card has a title that names it, a number, controls, the chart and a remark" do
    assigns = %{}

    doc =
      parse(~H"""
      <.chart_card id="card" title="Sales" value="$8,420" class="wide" data-x="1">
        <:actions><button>Week</button></:actions>
        Chart
        <:footer_note>Without tax</:footer_note>
      </.chart_card>
      """)

    assert [{"section", _, _}] = doc
    assert Floki.attribute(doc, "aria-labelledby") == ["card-title"]
    assert doc |> Floki.find("#card-title > h2") |> Floki.text() == "Sales"
    assert Floki.attribute(doc, "class") == ["lui-card lui-chart-card wide"]
    assert Floki.attribute(doc, "data-x") == ["1"]
    assert text(doc, "value") == "$8,420"
    assert text(doc, "actions") == "Week"
    assert text(doc, "content") == "Chart"
    assert text(doc, "footer") == "Without tax"
  end

  test "only the title and the chart are always there" do
    assigns = %{}
    doc = parse(~H|<.chart_card title="Sales">Chart</.chart_card>|)

    for name <- ~w(value actions footer),
        do: assert(Floki.find(doc, ".lui-chart-card__#{name}") == [])

    assert [id] = Floki.attribute(doc, "id")
    assert Floki.attribute(doc, "aria-labelledby") == ["#{id}-title"]
  end

  test "a heading of another level replaces the title" do
    assigns = %{}

    doc =
      parse(~H"""
      <.chart_card id="card"><:heading><h4>Sales</h4></:heading>Chart</.chart_card>
      """)

    assert doc |> Floki.find("#card-title > h4") |> Floki.text() == "Sales"
    assert Floki.find(doc, "h2") == []
  end

  test "zero is a number to show" do
    assigns = %{}

    assert text(parse(~H|<.chart_card title="Sales" value={0}>Chart</.chart_card>|), "value") ==
             "0"
  end

  test "range_controls still works, and warns" do
    :persistent_term.erase({LanternUI.Deprecated, {:chart_card, :range_controls}})
    assigns = %{}

    log =
      capture_log(fn ->
        doc =
          parse(~H"""
          <.chart_card title="Sales">
            <:range_controls><button>Week</button></:range_controls>
            Chart
          </.chart_card>
          """)

        assert text(doc, "actions") == "Week"
      end)

    assert log =~ "chart_card/1 range_controls is deprecated"
  end

  test "inside prose the title keeps the card's size and no heading margin" do
    # .lui-prose :where(h2) weighs one class and comes later in the file, so
    # the title rule needs two classes to win.
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ".lui-chart-card .lui-chart-card__title > * { margin: 0; font: inherit; }"
  end

  test "inside prose the table with the chart's data keeps its own margin and lines" do
    # `.lui-prose :where(table)` sets these three, so the chart has to say them too.
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/__table table { display: table; [^}]*margin: 0;/
    assert css =~ ~r/__table :is\(th, td\) { [^}]*border-width: 0 0 1px;/
  end
end
