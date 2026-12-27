defmodule LanternUI.GanttTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  @now ~U[2026-12-01 12:00:00Z]

  defp chart(assigns) do
    assigns =
      Map.merge(%{now: @now, from: DateTime.add(@now, -48, :hour), __changed__: nil}, assigns)

    ~H"""
    <.gantt id="g" label="Jobs" now={@now} from={@from} {assigns[:more] || []}>
      <.gantt_row
        from={@from}
        id="r"
        title="Import"
        open={false}
        on_toggle="toggle"
        bars={[
          %{
            from: @from,
            to: nil,
            label: "Running",
            live: true,
            navigate: "/r",
            parts: [
              %{label: "Read", from: @from},
              %{label: "Write", from: DateTime.add(@from, 1, :hour)}
            ]
          },
          %{
            from: @from,
            to: @now,
            label: "Done",
            color: "success",
            variant: "soft",
            size: "sm",
            tip: "Done"
          }
        ]}
        pins={[%{at: @now, count: 2, label: "2 errors", patch: "/e"}]}
      />
      <:legend color="success">Done</:legend>
      <:empty>Nothing</:empty>
    </.gantt>
    """
    |> rendered_to_string()
    |> Floki.parse_document!()
  end

  defp all(doc, selector, name), do: Floki.attribute(doc, selector, name)

  test "show_legend also keeps the bars, not the pins, below the rows" do
    legend = fn more, bars? ->
      assigns = %{now: @now, more: more, bars?: bars?, __changed__: nil}

      ~H"""
      <.gantt id="g" label="Jobs" now={@now} from={@now} {@more}>
        <:legend :if={@bars?} color="success">Done</:legend>
        <:legend color="danger" variant="pin">Stuck</:legend>
      </.gantt>
      """
      |> rendered_to_string()
      |> Floki.parse_document!()
    end

    assert [] = Floki.find(legend.([], true), ".lui-gantt-key")
    assert [] = Floki.find(legend.([show_legend: true], false), ".lui-gantt-key")
    doc = legend.([show_legend: true], true)

    assert doc |> Floki.find(".lui-gantt-key li") |> Enum.map(&String.trim(Floki.text(&1))) == [
             "Done"
           ]

    assert [_] = Floki.find(doc, ".lui-gantt-legend .lui-gantt-pin")
  end

  test "times are seconds from the start of the history, and it opens on the last day" do
    doc = chart(%{})
    assert all(doc, "#g", "style") == ["--a:86400;--s:89856;--now:172800"]
    assert all(doc, "a.lui-gantt-bar", "style") == ["--f:0;--t:var(--now)"]
    assert all(doc, "span.lui-gantt-bar[role=img]", "style") == ["--f:0;--t:172800"]

    assert all(doc, ".lui-gantt-bar > span", "style") == [
             "--f:0;--t:3600",
             "--f:3600;--t:var(--now)"
           ]

    assert all(doc, ".lui-gantt-pin[data-count]", "style") == ["--f:172800"]
  end

  test "a short history starts where it starts, and `start_at` wins" do
    from = DateTime.add(@now, -1, :hour)
    assert ["--a:0;" <> _] = all(chart(%{from: from}), "#g", "style")
    start = DateTime.add(@now, -2, :hour)
    assert ["--a:165600;" <> _] = all(chart(%{more: [start_at: start]}), "#g", "style")
  end

  test "bars, pins and rows say what they are" do
    doc = chart(%{more: [loaded: {DateTime.add(@now, -24, :hour), @now}, on_range: "load"]})
    assert all(doc, ".lui-gantt-track .lui-gantt-bar", "aria-label") == ["Running", "Done"]
    # The name holds the number that shows.
    assert Enum.all?(
             all(doc, ".lui-gantt-track .lui-gantt-pin", "aria-label"),
             &(&1 =~ ~r/, \d+$/)
           )

    assert all(doc, "[data-tip]", "data-size") == ["sm"]
    assert all(doc, ".lui-gantt-pin[data-count]", "href") == ["/e"]
    assert all(doc, ".lui-gantt-pin[data-count]", "data-color") == ["danger"]
    assert all(doc, "[phx-click=toggle]", "aria-expanded") == ["false"]
    assert all(doc, "[phx-click=toggle]", "phx-value-id") == ["r"]
    assert all(doc, "#g", "data-loaded-from") == ["86400"]
    assert Floki.find(doc, ".lui-gantt-map") == []
  end

  test "marks are places in the whole history" do
    doc = chart(%{more: [marks: [%{at: DateTime.add(@now, -12, :hour), color: "danger"}]]})
    assert all(doc, ".lui-gantt-map i", "style") == ["left:75.0%"]
    assert LanternUI.ARIAConformance.audit(Floki.raw_html(doc)) == []
  end

  test "no bars, pins or marks can be nil" do
    assigns = %{now: @now}

    doc =
      ~H"""
      <.gantt id="g" label="Jobs" now={@now} from={@now} marks={nil}>
        <.gantt_row from={@now} id="r" title="Import" bars={nil} pins={nil} />
      </.gantt>
      """
      |> rendered_to_string()
      |> Floki.parse_document!()

    assert [_] = Floki.find(doc, "#r")
    assert Floki.find(doc, "#g .lui-gantt-map, #r button") == []
  end

  test "a bar with a tip takes the focus, also without a link" do
    doc = chart(%{})
    assert all(doc, "[data-tip]", "tabindex") == ["0"]
    assert all(doc, ".lui-gantt-track a.lui-gantt-bar", "tabindex") == []
  end

  test "a row opens and closes for the component of its phx-target" do
    assigns = %{now: @now}

    doc =
      ~H"""
      <.gantt_row from={@now} id="r" title="Nightly" open on_toggle="toggle" phx-target="#jobs" />
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert all(doc, "button", "phx-target") == ["#jobs"]
    assert all(doc, "button", "aria-expanded") == ["true"]
    assert [_] = Floki.find(doc, ".lui-gantt-name[data-strong]")
  end

  test "on_range without loaded would never fire, so it says so" do
    assert_raise ArgumentError, ~r/loaded/, fn -> chart(%{more: [on_range: "load"]}) end
  end

  test "while it loads it holds the place of its rows, below its map and its axis" do
    assigns = %{now: @now}

    doc =
      ~H"""
      <.gantt id="g" label="Jobs" now={@now} from={@now} loading={4}>
        <:empty>Nothing has run yet.</:empty>
      </.gantt>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert [_] = Floki.find(doc, "#g[aria-busy=true] .lui-gantt-map")
    assert Floki.find(doc, ".lui-gantt-map b") == []
    assert length(Floki.find(doc, "li.lui-gantt-row[aria-hidden=true] .lui-gantt-track")) == 4
  end
end
