defmodule LanternUI.ChartsTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import ExUnit.CaptureLog
  import LanternUI.Charts
  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias LanternUI.Charts

  @two [
    %{id: "in", label: "In", points: [%{x: ~D[2026-12-01], y: 30}, %{x: ~D[2026-12-02], y: 40}]},
    %{id: "out", label: "Out", points: [%{x: ~D[2026-12-01], y: 10}, %{x: ~D[2026-12-02], y: 20}]}
  ]

  defp chart(attrs), do: render(&Charts.time_series_chart/1, attrs)
  defp render(component, attrs), do: component |> render_component(attrs) |> parse()
  defp parse(html), do: Floki.parse_fragment!(html)

  defp part(name), do: ".lui-time-series-chart__#{name}"
  defp text(doc, selector), do: for(node <- Floki.find(doc, selector), do: trimmed(node))
  defp trimmed(node), do: node |> Floki.text(sep: " ") |> String.split() |> Enum.join(" ")
  defp at(doc, selector, name), do: Floki.attribute(doc, selector, name)
  defp plot(doc, name), do: doc |> at("[data-part=plot]", name) |> List.first()
  defp numbers(texts), do: for(text <- texts, do: text |> Float.parse() |> elem(0))

  defp style(doc, selector, name) do
    for style <- at(doc, selector, "style"),
        [_, value] = Regex.run(~r/(?:^|;)#{name}:([^;]+)/, style),
        do: value
  end

  defp category(values) do
    points = for {y, i} <- Enum.with_index(values), do: %{x: "Name #{i}", y: y}
    [%{label: "Value", points: points}]
  end

  defp by_day(count) do
    points = for i <- 0..(count - 1), do: %{x: Date.add(~D[2026-01-01], i), y: i}
    [%{label: "Value", points: points}]
  end

  describe "time_series_chart draws" do
    test "a line for each series by default, from the first x to the last" do
      doc = chart(series: @two)

      assert at(doc, "#{part("series")} > svg", "x") == ["0.0%", "0.0%"]
      assert at(doc, "#{part("series")} > svg", "width") == ["100.0%", "100.0%"]
      # The axis goes from 0 to 40, and y goes down.
      assert [first, second] = at(doc, part("line"), "d")
      assert first == "M-200 10000V2500H0L10000 0H10200V10000"
      assert second == "M-200 10000V7500H0L10000 5000H10200V10000"
      assert text(doc, part("y-tick")) == ~w(0 10 20 30 40)
      assert at(doc, "div", "data-type") == ["line"]
    end

    test "an area as the same shape, which the type fills" do
      d = &(chart(series: @two, type: &1) |> at(part("line"), "d"))
      assert d.("area") == d.("line")
      assert chart(series: @two, type: "area") |> at("div", "data-type") == ["area"]
    end

    test "layers on each other for a stacked area, on both sides of zero" do
      series = [
        %{label: "A", points: [%{x: 1, y: 10}, %{x: 2, y: 20}]},
        %{label: "B", points: [%{x: 1, y: 10}, %{x: 2, y: 20}]},
        %{label: "C", points: [%{x: 1, y: -40}, %{x: 2, y: -40}]}
      ]

      doc = chart(series: series, type: "stacked_area", grid: false)
      # From -40 to 40: zero is in the middle. B goes on top of A, and A is drawn over it.
      assert at(doc, part("area"), "d") == [
               "M0 5000L0 10000L10000 10000L10000 5000Z",
               "M0 5000L0 2500L10000 0L10000 5000Z",
               "M0 5000L0 3750L10000 2500L10000 5000Z"
             ]

      doc = chart(series: @two, comparison: @two, type: "stacked_area")
      drawn = at(doc, "g[data-key]", "data-key")
      assert ["out", "in" | comparison] = drawn
      assert length(comparison) == 2
    end

    test "only points, without a line" do
      doc = chart(series: @two, type: "points")
      assert Floki.find(doc, "path") == []
      assert at(doc, part("point"), "cx") == ["0.0%", "100.0%", "0.0%", "100.0%"]
      assert at(doc, part("point"), "cy") == ["25.0%", "0.0%", "75.0%", "50.0%"]
    end

    test "bars side by side, and on each other when stacked" do
      doc = chart(series: @two, type: "bar")
      assert style(doc, "[data-part=plot]", "--lui-chart-bars") == ["2"]
      assert style(doc, part("series"), "--lui-chart-bar") == ["0", "1"]
      assert style(doc, "rect", "--at") == ["25.0%", "75.0%", "25.0%", "75.0%"]
      assert at(doc, "rect", "height") == ["75.0%", "100.0%", "25.0%", "50.0%"]

      doc = chart(series: @two, type: "stacked_bar")
      assert style(doc, "[data-part=plot]", "--lui-chart-bars") == ["1"]
      refute doc |> at(part("series"), "style") |> Enum.join() =~ "--lui-chart-bar"
      # The axis goes to 60: Out starts at 30 of In.
      assert at(doc, "rect", "y") == ["50.0%", "33.33%", "33.33%", "0.0%"]
    end

    test "one bar in the main color, by its x" do
      doc = chart(series: category([10, 20]), type: "bar", highlight: "Name 1")
      assert doc |> Floki.find("rect[data-highlight]") |> Floki.attribute("height") == ["100.0%"]
      assert Floki.find(chart(series: category([1]), type: "bar"), "[data-highlight]") == []
    end

    test "horizontal bars from the left, with the names beside them" do
      doc = chart(series: category([10, 20]), type: "bar", orientation: "horizontal")
      assert at(doc, "rect", "x") == ["0.0%", "0.0%"]
      assert at(doc, "rect", "width") == ["50.0%", "100.0%"]
      assert text(doc, part("y-tick")) == ["Name 0", "Name 1"]
      assert ["0" | _] = text(doc, part("x-tick"))
      assert plot(doc, "aria-orientation") == "vertical"
    end

    test "the orientation of bars only" do
      doc = chart(series: @two, orientation: "horizontal")
      assert text(doc, part("y-tick")) == ~w(0 10 20 30 40)
      assert plot(doc, "aria-orientation") == nil
    end

    test "curves that go through every point" do
      points = for {x, y} <- [{0, 0}, {1, 10}, {2, 10}, {3, 0}], do: %{x: x, y: y}
      d = &(chart(series: [%{points: points}], curve: &1) |> at(part("line"), "d") |> hd())

      assert d.("linear") =~ "L3333 0L6667 0"
      assert d.("step") =~ "H1667V0H3333"
      for curve <- ~w(monotone cardinal), do: assert(d.(curve) =~ ~r/C[\d ]+3333 0C/)
      # The flat top stays flat, where a cardinal curve bulges.
      assert d.("monotone") =~ "C4444 0 5556 0 6667 0"
      refute d.("cardinal") =~ "C4444 0 5556 0 6667 0"
    end
  end

  describe "gaps" do
    test "a nil breaks the line, and a missing x does not" do
      points = &for {x, y} <- &1, do: %{x: x, y: y}
      other = %{label: "All", points: points.(for x <- 1..5, do: {x, 1})}
      broken = %{label: "Broken", points: points.([{1, 1}, {2, 1}, {3, nil}, {4, 1}, {5, 1}])}
      sparse = %{label: "Sparse", points: points.([{1, 1}, {2, 1}, {4, 1}, {5, 1}])}

      doc = chart(series: [other, broken, sparse])
      runs = for g <- Floki.find(doc, part("series")), do: g |> Floki.find("path") |> length()
      assert runs == [1, 2, 1]
      assert text(doc, "tbody tr:nth-child(3)") == ["3 1 — —"]
      # Each x has its place, and then the end of every series that has a value there.
      assert ["0,0,0,0", "2500,0,0,0", "5000,0,,", "7500,0,0,0", _] =
               at(doc, "tbody tr", "data-at")
    end

    test "one value alone is a dot, because a line needs two" do
      doc = chart(series: [%{points: [%{x: 1, y: 1}, %{x: 2, y: nil}, %{x: 3, y: 5}]}])
      assert Floki.find(doc, "path") == []
      assert at(doc, part("point"), "cx") == ["0.0%", "100.0%"]
    end

    test "zero is a value" do
      doc = chart(series: [%{points: [%{x: 1, y: 0}, %{x: 2, y: 0}]}])
      assert [_] = Floki.find(doc, "path")
      assert Floki.find(doc, part("empty")) == []
    end
  end

  describe "axes" do
    test "every label is in the middle of its bars" do
      for count <- [2, 7, 12] do
        doc = chart(series: category(List.duplicate(5, count)), type: "bar")
        labels = style(doc, part("x-tick"), "left")
        assert length(labels) == count
        assert style(doc, "rect", "--at") == labels
      end
    end

    test "a label says how much room it needs, and a long name is cut off" do
      room = fn doc -> style(doc, part("x"), "--lui-chart-room") end
      assert room.(chart(series: by_day(365))) == ["9ch"]
      assert room.(chart(series: category([1, 2]), type: "bar")) == ["7ch"]
      long = [%{points: [%{x: "Europe, Middle East and Africa", y: 1}, %{x: "Asia", y: 2}]}]
      assert room.(chart(series: long, type: "bar")) == ["9ch"]
      assert style(chart(series: long), part("x"), "--lui-chart-ticks") == ["2"]
    end

    test "labels of many bars keep an even distance" do
      doc = chart(series: by_day(30), type: "bar")
      labels = doc |> style(part("x-tick"), "left") |> numbers()
      steps = for {a, b} <- Enum.zip(labels, tl(labels)), do: Float.round(b - a, 1)
      assert length(labels) in 4..6
      assert [_] = Enum.uniq(steps)
    end

    test "a time axis has round steps, whatever the points are" do
      doc = chart(series: by_day(365))
      labels = text(doc, part("x-tick"))
      assert hd(labels) == "Jan 2026"
      assert length(labels) in 4..6

      times = for i <- [0, 3, 58], do: %{x: DateTime.add(~U[2026-12-01 14:01:00Z], i * 60), y: i}
      assert ["14:15", "14:30", "14:45"] = text(chart(series: [%{points: times}]), part("x-tick"))
    end

    defp at_times(times), do: [%{points: for(time <- times, do: %{x: time, y: 1})}]

    defp x_labels(series, type \\ "line"),
      do: text(chart(series: series, type: type), part("x-tick"))

    test "days have no time of day, and hours of two days say which" do
      assert x_labels(by_day(2)) == ["Jan 1", "Jan 2"]
      assert x_labels(by_day(5)) == ["Jan 1", "Jan 2", "Jan 3", "Jan 4", "Jan 5"]
      assert x_labels(by_day(1)) == ["Jan 1, 2026"]

      hours = for i <- 0..8, do: DateTime.add(~U[2026-12-01 20:00:00Z], i * 3600)
      assert x_labels(at_times(hours)) == ["21:00", "Dec 2", "03:00"]

      two_days = for i <- 0..29, do: DateTime.add(~U[2026-12-01 00:00:00Z], i * 3600)
      assert ["Dec 1, 00:00", "Dec 1, 05:00" | _] = x_labels(at_times(two_days), "bar")

      one_day = Enum.take(two_days, 24)
      assert ["00:00", "04:00" | _] = x_labels(at_times(one_day), "bar")
    end

    test "bars per month or year say the year" do
      months = for year <- 2024..2026, month <- 1..12, do: Date.new!(year, month, 1)

      assert x_labels(at_times(months), "bar") ==
               ["Jan 2024", "Jul 2024", "Jan 2025", "Jul 2025", "Jan 2026", "Jul 2026"]

      assert x_labels(at_times([~D[2024-01-01], ~D[2025-01-01]]), "bar") == ["2024", "2025"]
      weeks = for i <- 0..104, do: Date.add(~D[2025-01-06], i * 7)
      assert ["Jan 6, 2025" | rest] = x_labels(at_times(weeks), "bar")
      assert length(rest) == length(Enum.uniq(rest))
    end

    test "seconds show when there are any" do
      times = for i <- [0, 5, 20], do: DateTime.add(~U[2026-12-01 14:00:00Z], i)
      assert ["14:00:00", "14:00:05" | _] = x_labels(at_times(times))
      assert ["Dec 1, 14:00:00" | _] = text(chart(series: at_times(times)), "tbody th")
    end

    test "start at zero, or fit the values with baseline auto" do
      series = [%{points: [%{x: 1, y: 101}, %{x: 2, y: 104}]}]
      assert ["0" | _] = text(chart(series: series), part("y-tick"))
      fitted = text(chart(series: series, baseline: "auto"), part("y-tick"))
      assert hd(fitted) == "101"
      assert Floki.find(chart(series: series, baseline: "auto"), part("zero")) == []
    end

    test "all ticks have the same decimals" do
      points = [%{x: 1, y: 0.2}, %{x: 2, y: 1.1}]

      assert ~w(0.0 0.2 0.4 0.6 0.8 1.0 1.2) =
               text(chart(series: [%{points: points}]), part("y-tick"))
    end

    test "grid and axes can go" do
      doc = chart(series: @two)
      assert Floki.find(doc, "#{part("grid")} line") != []

      assert Floki.find(chart(series: @two, grid: false), part("grid")) == []
      assert Floki.find(chart(series: @two, axes: false), part("labels")) == []
    end

    test "values take the format" do
      cells = &(chart(series: category([1234.5, -2]), value_format: &1) |> text("td"))
      assert cells.(:number) == ["1,234.50", "-2"]
      assert cells.(:currency) == ["$1,234.50", "-$2.00"]
      assert cells.(&"#{&1} kg") == ["1234.5 kg", "-2 kg"]

      doc = chart(series: category([1000, 2000]), value_format: :currency)
      assert text(doc, part("y-tick")) == ["$0", "$500", "$1k", "$1.5k", "$2k"]
    end

    test "large ticks are short when that is exact" do
      ticks = fn values, format ->
        text(
          chart(series: category(values), value_format: format, baseline: "auto"),
          part("y-tick")
        )
      end

      assert ["-2M", "-1M", "0", "1M", "2M"] = ticks.([-2_000_000, 2_000_000], :number)
      assert "$3B" in ticks.([0, 3.0e9], :currency)
      assert ["123,450", "123,451" | _] = ticks.([123_450, 123_454], :number)
      assert ["1000" | _] = ticks.([1000, 2000], &to_string/1)
      doc = chart(series: @two, reference_lines: [%{label: "Target", value: 1200}])
      assert text(doc, part("note")) == ["Target: 1,200"]
    end

    test "a small value is not rounded to nothing" do
      assert text(chart(series: category([0.0034])), "td") == ["0.0034"]
      doc = chart(series: category([1.0e-10, 2.0e-10]))
      assert text(doc, "td") == ["0.00000000010", "0.00000000020"]
      ticks = text(doc, part("y-tick"))
      assert length(ticks) > 2 and ticks == Enum.uniq(ticks)
    end
  end

  describe "colors and the legend" do
    test "a series has one color in the marks, the legend and the tooltip" do
      for type <- ~w(line area stacked_area bar stacked_bar points) do
        doc = chart(series: @two, type: type)
        expected = ["var(--lantern-chart-1)", "var(--lantern-chart-2)"]

        # The layers of an area are drawn from the last to the first.
        assert doc |> style(part("series"), "--lui-series-color") |> Enum.sort() == expected
        assert at(doc, "[data-key=in]", "style") |> hd() =~ hd(expected)

        for selector <- ["#{part("legend")} i", "[data-part=row] i"],
            do: assert(style(doc, selector, "--lui-series-color") == expected)
      end
    end

    test "falling values do not change it" do
      falling = [%{label: "Price", points: [%{x: 1, y: 9}, %{x: 2, y: -3}]}]
      doc = chart(series: falling, type: "area")
      assert style(doc, part("series"), "--lui-series-color") == ["var(--lantern-chart-1)"]
    end

    test "hiding a series keeps the color of the others" do
      doc = chart(series: @two, visible_series: ["out"])
      assert style(doc, part("series"), "--lui-series-color") == ["var(--lantern-chart-2)"]
      assert text(doc, "thead th") == ["Date", "Out"]
      assert chart(series: @two, visible_series: []) |> text(part("empty")) == ["No data"]
    end

    test "one series needs no legend" do
      doc = chart(series: @two)
      assert text(doc, "button[type=button]" <> part("legend-item")) == ["In", "Out"]
      assert at(doc, part("legend-item"), "value") == ["in", "out"]
      assert at(doc, part("legend-item"), "aria-pressed") == ["true", "true"]
      assert Floki.find(chart(series: [hd(@two)]), part("legend")) == []
    end

    test "a color of the caller cannot leave its declaration" do
      color = fn color ->
        [series] = category([1, 2])
        doc = chart(series: [Map.put(series, :color, color)])
        doc |> style(part("series"), "--lui-series-color") |> hd()
      end

      for good <- ["var(--brand)", "#f00", "oklch(0.7 0.1 20 / 50%)", "rebeccapurple"],
          do: assert(color.(good) == good)

      for bad <- ["red;position:fixed", "url(//x)", "URL(x)", "red\n;", "{", 5],
          do: assert(color.(bad) == "var(--lantern-chart-1)")
    end
  end

  describe "around the series" do
    test "a comparison is dashed at the same x, and named" do
      before = [%{id: "in", label: "In, before", points: [%{x: ~D[2026-12-01], y: 80}]}]
      doc = chart(series: @two, comparison: before, type: "bar")
      assert [_] = Floki.find(doc, part("comparison"))
      assert text(doc, part("legend-item")) == ["In", "Out", "In, before"]
      assert at(doc, "#{part("legend")} i", "data-comparison") == ["data-comparison"]
      # The axis reaches it, and its missing day adds no x.
      assert "80" in text(doc, part("y-tick"))
      assert length(Floki.find(doc, "tbody tr")) == 2
    end

    test "a reference line has its value on the axis, in the table, and by name" do
      doc = chart(series: @two, reference_lines: [%{label: "Target", value: 80}])
      assert "80" in text(doc, part("y-tick"))
      assert at(doc, "#{part("reference")} line", "y1") == ["0.0%"]
      assert text(doc, part("note")) == ["Target: 80"]
      assert text(doc, "tfoot tr") == ["Target 80"]

      doc =
        chart(
          series: @two,
          type: "bar",
          orientation: "horizontal",
          reference_lines: [%{label: "T", value: 20}]
        )

      assert at(doc, "#{part("reference")} line", "x1") == ["50.0%"]
    end

    test "an annotation is at its x, also between two points" do
      points = [%{x: ~D[2026-12-01], y: 1}, %{x: ~D[2026-12-05], y: 2}]
      note = %{label: "Release", x: ~D[2026-12-02]}
      outside = %{label: "Later", x: ~D[2027-01-01]}
      doc = chart(series: [%{points: points}], annotations: [note, outside])
      assert at(doc, "#{part("annotation")} line", "x1") == ["25.0%"]
      assert text(doc, part("note")) == ["Release"]
      # The plot is a slider, and a screen reader does not read what is in one.
      assert text(doc, "tfoot tr") == ["Release Dec 2, 2026"]

      doc = chart(series: category([1, 2]), annotations: [%{label: "Here", x: "Name 1"}])
      assert at(doc, "#{part("annotation")} line", "x1") == ["75.0%"]
      assert text(doc, "tfoot tr") == ["Here Name 1"]
    end

    test "glyphs puts a dot on every point" do
      assert Floki.find(chart(series: @two), part("point")) == []
      assert length(Floki.find(chart(series: @two, glyphs: true), part("point"))) == 4
    end

    test "a hero has no axes, grid or legend, and a gradient of its own" do
      doc = chart(id: "top", series: @two, type: "area", variant: "hero")
      for name <- ~w(labels grid legend), do: assert(Floki.find(doc, part(name)) == [])
      assert at(doc, "linearGradient, lineargradient", "id") == ["top-fill-0", "top-fill-1"]

      assert style(doc, part("line"), "fill") == ["url(#top-fill-0)", "url(#top-fill-1)"]

      assert [class] = at(doc, "#top", "class")
      assert class =~ "lui-time-series-chart--hero"
    end

    test "height, class and other attributes reach the element" do
      doc = chart(id: "c", series: @two, height: 90, class: "wide", rest: %{"data-x": "1"})
      assert style(doc, "#c", "--lui-chart-height") == ["90px"]
      assert at(doc, "#c", "class") == ["lui-time-series-chart wide"]
      assert at(doc, "#c", "data-x") == ["1"]
    end

    test "without data it says so" do
      nothing = [%{label: "A", points: [%{x: 1, y: nil}]}]

      for series <- [[], nil, nothing] do
        doc = chart(series: series, empty: "No sales yet", data_table: "disclosure")
        assert text(doc, part("empty")) == ["No sales yet"]
        assert Floki.find(doc, "svg, table, details, [tabindex]") == []
      end
    end
  end

  describe "without a picture" do
    test "the plot is one tab stop that says the values" do
      doc = chart(series: @two, aria_label: "Traffic")
      assert [_] = Floki.find(doc, "[tabindex], a, summary")
      assert plot(doc, "role") == "slider"
      assert plot(doc, "aria-label") == "Traffic"
      assert plot(doc, "aria-valuemax") == "2"
      assert plot(doc, "aria-valuetext") == "Dec 1, 2026. In: 30, Out: 10"
      assert at(doc, "svg", "aria-hidden") |> hd() == "true"
    end

    test "a table has every value, hidden or under a button" do
      doc = chart(series: @two, aria_label: "Traffic")
      assert text(doc, ".lui-sr-only caption") == ["Traffic"]
      assert text(doc, "tbody tr") == ["Dec 1, 2026 30 10", "Dec 2, 2026 40 20"]

      doc = chart(series: @two, data_table: "disclosure")
      assert text(doc, "details summary") == ["Show the values"]
      assert Floki.find(doc, ".lui-sr-only") == []
      assert length(Floki.find(doc, "details tbody tr")) == 2
      assert text(chart(series: category([1])), "thead th") == ["Category", "Value"]
    end

    test "a stack has a total, in the table and in the tooltip" do
      for type <- ~w(stacked_bar stacked_area) do
        doc = chart(series: @two, type: type, value_format: :currency)
        assert text(doc, "thead th") == ["Date", "In", "Out", "Total"]
        assert hd(text(doc, "tbody tr")) == "Dec 1, 2026 $30.00 $10.00 $40.00"
        assert text(doc, "[data-part=total]") == ["Total"]
        assert plot(doc, "aria-valuetext") =~ "Out: $10.00, Total: $40.00"
      end

      # Not of an earlier period, and not of one series.
      doc = chart(series: @two, comparison: @two, type: "stacked_bar")
      assert hd(text(doc, "tbody tr")) == "Dec 1, 2026 30 10 30 10 40"

      for doc <- [
            chart(series: @two, type: "bar"),
            chart(series: [hd(@two)], type: "stacked_bar")
          ],
          do: assert(Floki.find(doc, "[data-part=total]") == [])
    end

    test "text of the caller is escaped" do
      evil = "<img src=x>"

      html =
        render_component(&Charts.time_series_chart/1,
          series: [
            %{id: evil, label: evil, points: [%{x: evil, y: 1}]},
            %{label: evil, points: []}
          ],
          comparison: [%{label: evil, points: [%{x: evil, y: 1}]}],
          reference_lines: [%{label: evil, value: 1}],
          annotations: [%{label: evil, x: evil}],
          value_format: fn _ -> evil end,
          on_select: "x",
          aria_label: evil
        )

      refute html =~ "<img"
    end
  end

  describe "events" do
    test "on_select and on_hover send the values as the caller wrote them" do
      extra = [%{id: "in", label: "Before", points: [%{x: ~D[2026-12-01], y: 1}]}]
      doc = chart(id: "c", series: @two, comparison: extra, on_select: "open", on_hover: "look")
      assert at(doc, "#c", "data-on-select") == ["open"]
      assert at(doc, "#c", "data-on-hover") == ["look"]

      assert at(doc, "[data-part=row]", "data-key") == ["in", "out", "comparison:in:2"]

      assert doc |> at("tbody tr", "data-event") |> Enum.map(&Jason.decode!/1) == [
               ["2026-12-01", 30, 10, 1],
               ["2026-12-02", 40, 20, nil]
             ]
    end

    test "nothing is sent to a chart without them" do
      doc = chart(id: "c", series: @two)

      for name <- ~w(data-event data-on-select data-on-hover),
          do: assert(at(doc, "[#{name}]", name) == [])
    end
  end

  describe "what a caller may pass" do
    test "dates, times, numbers, text and Decimal, with atom or string keys" do
      labels = fn xs ->
        points = for x <- xs, do: %{"x" => x, "y" => 1}
        text(chart(series: [%{"label" => "A", "points" => points}]), "tbody th")
      end

      assert labels.([~D[2026-12-01], "2026-12-02"]) == ["Dec 1, 2026", "Dec 2, 2026"]

      assert labels.([~U[2026-12-01 09:05:00Z], ~N[2026-12-01 10:00:00]]) == [
               "Dec 1, 09:05",
               "Dec 1, 10:00"
             ]

      assert labels.(["2026-12-01T09:05:00+01:00"]) == ["Dec 1, 08:05"]
      assert labels.([2, 1.5]) == ["1.50", "2"]
      assert labels.(["10 kg", "5 kg"]) == ["10 kg", "5 kg"]
    end

    test "points in any order, and only the first of two at one x" do
      points = [%{x: 2, y: 20}, %{x: 1, y: 10}, %{x: 2, y: 99}]
      assert text(chart(series: [%{points: points}]), "td") == ["10", "20"]
    end

    test "a point without an x is skipped, also when no other is left" do
      for point <- [%{x: nil, y: 99}, %{"x" => nil, "y" => 99}] do
        assert text(chart(series: [%{points: [%{x: 1, y: 10}, point]}]), "td") == ["10"]
        assert Floki.find(chart(series: [%{points: [point]}]), "[data-part=plot]") == []
      end
    end

    test "a point that cannot be drawn is a mistake that says so" do
      for point <- [%{x: 2, y: "12"}, %{x: 3}, %{date: 1, value: 2}, nil] do
        assert_raise ArgumentError, ~r/a point of a time_series_chart has.*got: /, fn ->
          chart(series: [%{points: [%{x: 1, y: 1}, point]}])
        end
      end
    end

    test "and so is a type that does not exist" do
      message = ~r/the type of a time_series_chart is one of line, area, .*got: "pie"/
      assert_raise ArgumentError, message, fn -> chart(series: @two, type: "pie") end
      assert_raise ArgumentError, ~r/the curve/, fn -> chart(series: @two, curve: "wavy") end
    end

    test "but not two kinds of x" do
      series = [%{points: [%{x: 1, y: 1}, %{x: "Asia", y: 1}]}]

      assert_raise ArgumentError, ~r/mixed: numbers, category strings/, fn ->
        chart(series: series)
      end
    end

    test "the atoms and names of 0.12" do
      doc =
        chart(
          id: "c",
          series: @two,
          type: :grouped_bar,
          orientation: :horizontal,
          data_table: :disclosure
        )

      assert at(doc, "#c", "data-type") == ["bar"]
      assert plot(doc, "aria-orientation") == "vertical"
      assert [_] = Floki.find(doc, "details")

      for name <- [:select_event, :hover_event, :width, :y_min],
          do: :persistent_term.erase({LanternUI.Deprecated, {:time_series_chart, name}})

      log =
        capture_log(fn ->
          old = %{select_event: "open", hover_event: "look", width: 640, y_min: 0}
          doc = chart(id: "c", series: @two, rest: old)
          assert at(doc, "#c", "width") == []
          assert at(doc, "#c", "data-on-select") == ["open"]
          assert at(doc, "#c", "data-on-hover") == ["look"]
          assert at(doc, "#c", "select_event") == []
        end)

      assert log =~ "use on_select instead"
      assert log =~ "use on_hover instead"

      assert log =~
               "time_series_chart/1 width is deprecated and will be removed in 1.0; use a width on its container"

      assert log =~ ~s|use baseline="auto"|
    end

    for {name, %{attrs: attrs}} <- Charts.__components__(),
        %{required: false, type: type, name: attr} <- attrs,
        type != :global do
      test "#{name} renders with #{attr}={nil}" do
        slot = [%{__slot__: :inner_block, inner_block: fn _, _ -> "Chart" end}]
        points = [%{x: "2026-12-01", y: 1, date: "2026-12-01", value: 1, time: "2026-12-01"}]

        series =
          case unquote(name) do
            :sparkline -> [1, 2]
            :area_chart -> points
            _ -> [%{label: "A", points: points}, %{label: "B", points: points}]
          end

        base =
          if unquote(name) == :chart_card,
            do: %{title: "Title", inner_block: slot},
            else: %{series: series, aria_label: "Name"}

        capture_log(fn ->
          for more <- variations(unquote(name)) do
            assigns = base |> Map.merge(more) |> Map.put(unquote(attr), nil)
            html = render_component(Function.capture(Charts, unquote(name), 1), assigns)
            assert html =~ "<" or assigns.series == nil
          end
        end)
      end
    end
  end

  defp variations(:time_series_chart),
    do: [%{}, %{type: "bar", data_table: "disclosure"}, %{variant: "hero"}]

  defp variations(_), do: [%{}]

  describe "patches" do
    # The size of what LiveView sends for `change`, after a first render of `assigns`.
    defp patch(assigns, change) do
      alias Phoenix.LiveView.{Diff, Rendered, Socket}

      html = fn assigns, changed ->
        assigns = Map.put(assigns, :__changed__, changed)

        %Rendered{} =
          ~H|<.time_series_chart id="c" type={@type} height={@height} series={@series} />|
      end

      {_, prints, components} =
        Diff.render(
          %Socket{},
          html.(assigns, nil),
          Diff.new_fingerprints(),
          Diff.new_components()
        )

      changed = Map.new(change, fn {key, _} -> {key, true} end)

      {diff, _, _} =
        Diff.render(%Socket{}, html.(Map.merge(assigns, change), changed), prints, components)

      diff |> inspect(limit: :infinity, printable_limit: :infinity) |> byte_size()
    end

    test "send what changed, and not the values again" do
      assigns = %{type: "line", height: 200, series: by_day(365)}
      assert patch(assigns, %{type: "area"}) < 1000
      assert patch(assigns, %{height: 300}) < 200
      assert patch(assigns, %{series: by_day(364)}) > 5000
    end

    test "one new value sends its row and the line of its series" do
      three = fn y ->
        [other] = by_day(90)
        points = List.update_at(other.points, 40, &%{&1 | y: y})
        [Map.put(other, :id, "a"), %{id: "b", points: points}, Map.put(other, :id, "c")]
      end

      for {type, most} <- [{"line", 2100}, {"area", 2100}, {"bar", 1200}, {"stacked_bar", 1500}] do
        size = patch(%{type: type, height: 200, series: three.(1)}, %{series: three.(50)})
        assert size < most, "#{type}: #{size} B"
      end
    end
  end

  describe "sparkline" do
    test "bars start at zero; a zero is a thin line and a nil is nothing" do
      doc = render(&Charts.sparkline/1, variant: "bar", series: [4, 0, nil, -4, 2])
      assert at(doc, "rect", "height") == ["50.0%", "1", "50.0%", "25.0%"]
      assert at(doc, "rect", "y") == ["0.0%", "50.0%", "50.0%", "25.0%"]
      assert at(doc, "rect", "x") == ["3.0%", "23.0%", "63.0%", "83.0%"]
      assert Floki.find(doc, "path, circle") == []

      assert doc = render(&Charts.sparkline/1, variant: "bar", series: [0, 0])
      assert at(doc, "rect", "height") == ["1", "1"]
      assert Floki.find(render(&Charts.sparkline/1, variant: "bar", series: []), "svg") == []
    end

    test "is the shape of the numbers, with a dot on the last" do
      doc =
        render(&Charts.sparkline/1,
          series: [1, 3, 2],
          height: 20,
          class: "wide",
          rest: %{style: "color: red"}
        )

      assert [{"svg", _, _}] = doc
      assert at(doc, ".lui-sparkline", "height") == ["20"]
      assert at(doc, ".lui-sparkline", "class") == ["lui-sparkline wide"]
      assert at(doc, ".lui-sparkline", "style") == ["color: red"]
      assert ["M-200 10000V9000H0C" <> _] = at(doc, "path", "d")
      assert at(doc, "circle", "cy") == ["50.0%"]
    end

    test "a nil keeps its place and breaks the line" do
      doc = render(&Charts.sparkline/1, series: [1, 2, nil, 4, nil, 6, 7, nil, nil])
      assert at(doc, "svg > svg", "x") == ["0.0%", "62.5%"]
      assert at(doc, "svg > svg", "width") == ["12.5%", "12.5%"]
      # The 4 alone, and the 7 where the numbers end.
      assert at(doc, "circle", "cx") == ["37.5%", "75.0%"]
      assert render(&Charts.sparkline/1, series: [nil, nil]) == []

      assert_raise ArgumentError, ~r/a sparkline draws numbers and nil, got: "12"/, fn ->
        render(&Charts.sparkline/1, series: [1, "12"])
      end
    end

    test "the color of 0.12 still works, and warns" do
      :persistent_term.erase({LanternUI.Deprecated, {:sparkline, :color}})

      log =
        capture_log(fn ->
          doc = render(&Charts.sparkline/1, series: [1, 2], rest: %{color: "var(--loss)"})
          assert at(doc, ".lui-sparkline", "style") == ["color:var(--loss)"]
        end)

      assert log =~
               ~s|sparkline/1 color is deprecated and will be removed in 1.0; use style="color: ..." instead|
    end

    test "is hidden from screen readers until it has a name" do
      doc = render(&Charts.sparkline/1, series: [1, 2])
      assert at(doc, ".lui-sparkline", "aria-hidden") == ["true"]
      assert at(doc, ".lui-sparkline", "role") == []

      doc = render(&Charts.sparkline/1, series: [1, 2], aria_label: "Rising")
      assert at(doc, ".lui-sparkline", "aria-hidden") == []
      assert at(doc, ".lui-sparkline", "role") == ["img"]
      assert at(doc, ".lui-sparkline", "aria-label") == ["Rising"]
    end

    test "is a flat line for one number, and nothing for none" do
      doc = render(&Charts.sparkline/1, series: [5])
      assert at(doc, "circle", "cy") == ["50.0%"]
      assert render(&Charts.sparkline/1, series: []) == []
    end
  end

  describe "the deprecated charts draw a time_series_chart" do
    setup do
      for name <- [:area_chart, :line_chart],
          do: :persistent_term.erase({LanternUI.Deprecated, name})

      :ok
    end

    test "area_chart" do
      series =
        for {day, y} <- [{1, 5}, {2, 6}, {9, 7}, {10, 8}],
            do: %{date: Date.new!(2026, 12, day), value: y}

      log =
        capture_log(fn ->
          doc =
            render(Function.capture(Charts, :area_chart, 1),
              id: "a",
              series: series,
              gap_after_days: 3,
              smooth: false,
              zero_baseline: false
            )

          assert at(doc, "#a", "data-type") == ["area"]
          assert length(Floki.find(doc, part("line"))) == 2
          assert hd(text(doc, part("y-tick"))) == "5"

          doc = render(Function.capture(Charts, :area_chart, 1), id: "a", series: series)
          assert [d] = at(doc, part("line"), "d")
          assert d =~ "C"
          assert hd(text(doc, part("y-tick"))) == "0"
        end)

      assert log =~ ~s|use <.time_series_chart type="area"> instead|
    end

    test "line_chart" do
      points = [{~U[2026-12-01 14:00:00Z], 1}, %{"time" => "2026-12-01T15:00:00Z", "value" => 2}]

      log =
        capture_log(fn ->
          doc =
            render(Function.capture(Charts, :line_chart, 1),
              series: [%{label: "web", color: "#f00", points: points}]
            )

          assert text(doc, "tbody tr") == ["Dec 1, 14:00 1", "Dec 1, 15:00 2"]
          assert style(doc, part("series"), "--lui-series-color") == ["#f00"]
        end)

      assert log =~ "use <.time_series_chart> instead"
    end
  end
end
