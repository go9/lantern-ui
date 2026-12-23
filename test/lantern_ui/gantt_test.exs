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
    # A tooltip takes its name from its own text.
    violations = LanternUI.ARIAConformance.audit(Floki.raw_html(doc))
    assert Enum.reject(violations, &(&1.role == "tooltip")) == []
  end
end
