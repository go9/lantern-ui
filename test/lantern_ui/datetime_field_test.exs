defmodule LanternUI.DatetimeFieldTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.DatetimeField
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]
  alias LanternUI.Components.DatetimeField

  defp parse(assigns),
    do: (&datetime_field/1) |> render_component(assigns) |> Floki.parse_fragment!()

  defp parts(doc), do: Floki.attribute(doc, "[role=spinbutton]", "value")
  defp keys(doc), do: Floki.attribute(doc, "[role=spinbutton]", "data-key")
  defp value(doc), do: Floki.attribute(doc, "input[aria-hidden]", "value")

  test "one input has the name and the value, the parts have no name" do
    doc = parse(id: "due", name: "due", value: "2026-02-03")

    assert Floki.attribute(doc, "input[name]", "name") == ["due"]
    assert Floki.attribute(doc, "#due", "value") == ["2026-02-03"]
    assert keys(doc) == ~w(month day year)
    assert parts(doc) == ~w(02 03 2026)
    assert Floki.attribute(doc, "[role=spinbutton]", "aria-valuenow") == ~w(2 3 2026)
  end

  test "dates and times, as structs or as text, give the value of the mode" do
    for {mode, value, text} <- [
          {"date", ~D[2026-02-03], "2026-02-03"},
          {"date", ~N[2026-02-03 14:30:05], "2026-02-03"},
          {"time", ~T[08:45:00.123456], "08:45:00.123"},
          {"time", ~N[2026-02-03 14:30:05], "14:30:05.000"},
          {"time", "08:45", "08:45"},
          {"datetime", ~N[2026-02-03 14:30:05.5], "2026-02-03T14:30:05.500"},
          {"datetime", ~U[2026-02-03 14:30:05Z], "2026-02-03T14:30:05.000"},
          {"datetime", ~D[2026-02-03], "2026-02-03T00:00:00.000"},
          {"datetime", "2026-02-03T14:30", "2026-02-03T14:30"}
        ] do
      doc = parse(mode: mode, value: value)
      assert Floki.attribute(doc, "[role=group]", "data-mode") == [mode]
      assert value(doc) == [text]
      assert length(parts(doc)) == length(keys(doc))
    end
  end

  test "an empty or unreadable value shows placeholders" do
    for value <- [nil, "", "tomorrow", "2026-02-31"] do
      doc = parse(value: value)
      assert value(doc) == []
      assert parts(doc) == []
      assert Floki.attribute(doc, "[role=spinbutton]", "placeholder") == ~w(mm dd yyyy)
      assert Floki.attribute(doc, "[role=spinbutton]", "aria-valuetext") == ~w(empty empty empty)
    end
  end

  test "the clock has twelve hours" do
    for {time, shown} <- [
          {~T[00:15:00], ~w(12 15 AM)},
          {~T[08:45:00], ~w(08 45 AM)},
          {~T[12:15:00], ~w(12 15 PM)},
          {~T[14:30:00], ~w(02 30 PM)}
        ],
        do: assert(parts(parse(mode: "time", value: time)) == shown)
  end

  test "precision sets the smallest part, and atoms still work" do
    time = ~T[14:30:05.123]
    assert parts(parse(mode: "time", precision: "minute", value: time)) == ~w(02 30 PM)
    assert parts(parse(mode: "time", precision: "second", value: time)) == ~w(02 30 05 PM)

    for {mode, precision} <- [{"datetime", "millisecond"}, {:datetime, :millisecond}] do
      doc = parse(mode: mode, precision: precision, value: ~N[2026-02-03 14:30:05.123])
      assert parts(doc) == ~w(02 03 2026 02 30 05 123 PM)
      assert Floki.text(doc) =~ "//, ::."
    end
  end

  test "format sets the order of the date and the clock, each half on its own" do
    at = ~N[2026-02-03 14:30:00]
    first = fn doc -> Floki.attribute(doc, "[role=spinbutton]", "placeholder") end

    for {format, keys, parts, between} <- [
          {"dd.mm.yyyy 24h", ~w(day month year hour minute), ~w(03 02 2026 14 30), ".., :"},
          {"yyyy-mm-dd", ~w(year month day hour minute meridiem), ~w(2026 02 03 02 30 PM),
           "--, :"},
          {"yyyy. mm. dd.", ~w(year month day hour minute meridiem), ~w(2026 02 03 02 30 PM),
           ". . , :"},
          {"24h", ~w(month day year hour minute), ~w(02 03 2026 14 30), "//, :"},
          {"12h", ~w(month day year hour minute meridiem), ~w(02 03 2026 02 30 PM), "//, :"}
        ] do
      doc = parse(mode: "datetime", format: format, value: at)
      assert keys(doc) == keys
      assert parts(doc) == parts
      assert Floki.text(doc) =~ between
      assert value(doc) == ["2026-02-03T14:30:00.000"]
    end

    assert first.(parse(format: "dd.mm.yyyy")) == ~w(dd mm yyyy)
    assert parts(parse(mode: "time", format: "24h", value: ~T[00:15:00])) == ~w(00 15)

    for wrong <- ["dd/mm/yy", "mm/mm/yyyy", "dd.mm.yyyy 24", "de", ""],
        do: assert_raise(ArgumentError, ~r/dd.mm.yyyy/, fn -> parse(format: wrong) end)
  end

  test "the parts have names, and only the browser knows which one is the tab stop" do
    doc = parse(mode: "datetime")

    assert Floki.attribute(doc, "[role=spinbutton]", "aria-label") ==
             ["month", "day", "year", "hour", "minute", "AM/PM"]

    assert Floki.attribute(doc, "button", "tabindex") == ["-1"]
  end

  test "aria-* names the group, the rest goes to the input" do
    rest = %{"aria-label": "Due", "aria-invalid": "true", "phx-change": "due", required: true}
    doc = parse(id: "due", class: "wide", rest: rest)

    assert Floki.attribute(doc, "[role=group]", "aria-label") == ["Due"]
    assert Floki.attribute(doc, "[role=group]", "data-invalid") == ["true"]
    assert Floki.attribute(doc, "[role=group]", "class") == ["lui-input-wrap lui-dtf wide"]
    assert Floki.attribute(doc, "#due", "phx-change") == ["due"]
    assert Floki.find(doc, "#due[required]") != []
    assert Floki.attribute(parse(mode: "time"), "[role=group]", "aria-label") == ["Time"]
  end

  test "disabled blocks every input and has no clear button" do
    doc = parse(disabled: true)
    assert Floki.find(doc, "input:not([disabled]), button") == []
    assert Floki.find(doc, "[role=group][data-disabled]") != []
    assert Floki.find(parse(disabled: false), "[disabled], [data-disabled]") == []
  end

  test "suffix ends the field" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.datetime_field>
        <:suffix>UTC</:suffix>
      </.datetime_field>
      """)

    assert html =~ ~r/UTC\s*<\/div>\s*$/
  end

  for %{required: false, type: type, name: attr} <-
        DatetimeField.__components__().datetime_field.attrs,
      type != :global do
    test "renders with #{attr}={nil}" do
      assert keys(parse([{unquote(attr), nil}])) == ~w(month day year)
    end
  end
end
