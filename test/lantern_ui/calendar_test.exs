defmodule LanternUI.CalendarTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Calendar
  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias LanternUI.Components.Calendar

  defp parse(assigns), do: (&calendar/1) |> render_component(assigns) |> Floki.parse_fragment!()
  defp days(doc, filter \\ ""), do: Floki.attribute(doc, ".lui-cal-day#{filter}", "data-date")

  test "shows six weeks of the month of the picked day" do
    for selected <- [~D[2026-02-03], "2026-02-03"] do
      doc = parse(selected: selected)

      assert length(days(doc)) == 42
      assert Floki.text(Floki.find(doc, "[aria-live]")) == "February 2026"
      assert Floki.attribute(doc, "[role=grid]", "aria-label") == ["February 2026"]
      assert days(doc, "[aria-selected=true]") == ["2026-02-03"]
      assert days(doc, "[tabindex='0']") == ["2026-02-03"]
      assert Floki.attribute(doc, ".lui-cal", "data-value") == ["2026-02-03"]

      assert Floki.attribute(doc, "[data-date='2026-02-03']", "aria-label") ==
               ["Tuesday, February 3, 2026"]
    end
  end

  test "month wins over the month of the picked day, which stays picked" do
    doc = parse(month: ~D[2026-01-01], selected: ~D[2026-02-03])

    assert Floki.text(Floki.find(doc, "[aria-live]")) == "January 2026"
    assert days(doc, "[tabindex='0']") == ["2026-01-01"]
    assert days(doc, "[aria-selected=true]") == ["2026-02-03"]
    assert Floki.attribute(doc, ".lui-cal", "data-month") == ["2026-01-01"]
  end

  test "without a day it shows this month" do
    today = Date.utc_today()
    assert days(parse([]), "[tabindex='0']") == [to_string(today)]
  end

  test "names the month and the year on show, and stops at the limits" do
    disabled = &Floki.attribute(&1, ".lui-cal-nav[disabled]", "data-part")

    doc = parse(month: ~D[2026-02-10], min: ~D[2026-02-01], max: ~D[2026-03-01])
    options = for option <- Floki.find(doc, "option"), do: option |> Floki.text() |> String.trim()
    assert options == ["February", "2026"]
    assert disabled.(doc) == ["prev"]

    assert disabled.(parse(month: ~D[2026-02-10], min: ~D[2026-01-31], max: ~D[2026-02-28])) ==
             ["next"]

    assert disabled.(parse(month: ~D[2026-02-10])) == []
  end

  test "text that is no day is no day" do
    today = to_string(Date.utc_today())

    for attr <- [:selected, :month, :min, :max] do
      doc = parse([{attr, "tomorrow"}])
      assert days(doc, "[tabindex='0']") == [today]
      assert days(doc, "[disabled], .lui-cal-day[aria-selected]") == []
    end
  end

  test "week_start sets the first column" do
    for {week_start, first_name, first_day} <- [
          {0, "Su", "2026-02-01"},
          {1, "Mo", "2026-01-26"},
          {6, "Sa", "2026-01-31"}
        ] do
      doc = parse(month: ~D[2026-02-01], week_start: week_start)
      assert doc |> Floki.find(".lui-cal-wd") |> hd() |> Floki.text() == first_name
      assert hd(days(doc)) == first_day
      assert Floki.attribute(doc, ".lui-cal", "data-week-start") == ["#{week_start}"]
    end
  end

  test "days outside min and max are disabled, those of other months are marked" do
    doc = parse(month: ~D[2026-02-01], min: "2026-02-10", max: ~D[2026-02-12])
    assert days(doc) -- days(doc, "[disabled]") == ~w(2026-02-10 2026-02-11 2026-02-12)
    assert Floki.attribute(doc, ".lui-cal", "data-min") == ["2026-02-10"]
    assert Floki.attribute(doc, ".lui-cal", "data-max") == ["2026-02-12"]
    assert "2026-03-01" in days(doc, "[data-outside]")
    refute "2026-02-28" in days(doc, "[data-outside]")
  end

  test "Tab goes to a day that can be picked" do
    assert days(parse(month: ~D[2026-02-01], min: ~D[2026-02-10]), "[tabindex='0']") == [
             "2026-02-10"
           ]

    assert days(parse(month: ~D[2026-02-28], max: ~D[2026-02-10]), "[tabindex='0']") == [
             "2026-02-10"
           ]
  end

  test "on_change, class and other attributes reach the root" do
    doc = parse(id: "cal", on_change: "pick", class: "wide", rest: %{"phx-target": "#form"})
    assert Floki.attribute(doc, "#cal", "data-on-change") == ["pick"]
    assert Floki.attribute(doc, "#cal", "class") == ["lui-cal wide"]
    assert Floki.attribute(doc, "#cal", "phx-target") == ["#form"]
  end

  for %{required: false, type: type, name: attr} <- Calendar.__components__().calendar.attrs,
      type != :global do
    test "renders with #{attr}={nil}" do
      assert length(days(parse([{unquote(attr), nil}]))) == 42
    end
  end
end
