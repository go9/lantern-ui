defmodule LanternUI.DatePickerTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.DatePicker
  import Phoenix.LiveViewTest
  alias LanternUI.Components.DatePicker

  @endpoint LanternUI.TestEndpoint

  defp parse(component \\ &date_picker/1, assigns),
    do: component |> render_component(assigns) |> Floki.parse_fragment!()

  defp field(params, name, opts), do: to_form(params, [as: :trip] ++ opts)[name]

  test "each picker edits its own kind of value" do
    for {picker, value, text, keys, calendars} <- [
          {&date_picker/1, ~D[2026-02-03], "2026-02-03", 3, 1},
          {&date_time_picker/1, ~N[2026-02-03 14:30:00], "2026-02-03T14:30:00.000", 6, 1},
          {&time_picker/1, ~T[08:45:00], "08:45:00.000", 3, 0}
        ] do
      doc = parse(picker, id: "at", name: "at", value: value)

      assert Floki.attribute(doc, "input[name=at]", "value") == [text]
      assert length(Floki.find(doc, "[role=spinbutton]")) == keys
      assert length(Floki.find(doc, "#at-calendar[role=dialog]")) == calendars
      assert length(Floki.find(doc, "[data-part=toggle][aria-haspopup=dialog]")) == calendars
    end
  end

  test "precision reaches the parts of the time" do
    for picker <- [&date_time_picker/1, &time_picker/1] do
      doc = parse(picker, precision: "millisecond")
      assert Floki.find(doc, "[data-key=millisecond]") != []
    end
  end

  test "the label belongs to the input and names the group" do
    doc = parse(id: "due", label: "Due date", sublabel: "Optional", description: "In Rome")

    assert Floki.attribute(doc, "label", "for") == ["due"]
    assert Floki.attribute(doc, "[role=group]", "aria-label") == ["Due date"]
    assert Floki.text(doc) =~ "Optional"
    assert Floki.text(doc) =~ "In Rome"
  end

  test "field gives id, name, value and errors" do
    errors = [due: {"is in the past", []}]
    doc = parse(field: field(%{"due" => "2026-05-10"}, :due, errors: errors))

    assert Floki.attribute(doc, "#trip_due", "name") == ["trip[due]"]
    assert Floki.attribute(doc, "#trip_due", "value") == ["2026-05-10"]
    assert doc |> Floki.find("#trip_due-error") |> Floki.text() =~ "is in the past"

    unused = %{"due" => "", "_unused_due" => ""}
    refute parse(field: field(unused, :due, errors: errors)) |> Floki.text() =~ "is in the past"
  end

  test "an error turns the field red, is announced with it and takes the place of the help" do
    doc = parse(id: "due", help_text: "Any day", errors: ["is closed", "is late"])

    assert Floki.attribute(doc, "[role=group]", "aria-invalid") == ["true"]
    assert Floki.attribute(doc, "[role=group]", "aria-describedby") == ["due-error due-error-2"]
    assert Floki.find(doc, ".lui-input-wrap[data-invalid]") != []

    assert doc |> Floki.find(".lui-error") |> Floki.attribute("id") == [
             "due-error",
             "due-error-2"
           ]

    refute Floki.text(doc) =~ "Any day"

    doc = parse(id: "due", help_text: "Any day")
    assert Floki.text(doc) =~ "Any day"
    assert Floki.find(doc, "[aria-invalid], [data-invalid]") == []
    assert Floki.attribute(doc, "[role=group]", "aria-describedby") == ["due-help"]
  end

  test "the calendar gets its limits, as dates or as text" do
    for {min, max} <- [{"2026-01-01", "2026-12-31"}, {~D[2026-01-01], ~D[2026-12-31]}] do
      doc = parse(min: min, max: max, week_start: 1)
      assert Floki.attribute(doc, "[role=dialog]", "data-min") == ["2026-01-01"]
      assert Floki.attribute(doc, "[role=dialog]", "data-max") == ["2026-12-31"]
      assert Floki.attribute(doc, "[role=dialog]", "data-week-start") == ["1"]
    end
  end

  test "the button of the calendar is a tab stop" do
    assert Floki.attribute(parse([]), "[data-part=toggle]", "tabindex") == []
  end

  test "disabled blocks the inputs and the button" do
    assert Floki.find(parse(disabled: true), "input:not([disabled]), button:not([disabled])") ==
             []

    assert Floki.find(parse(disabled: false), "[disabled]") == []
  end

  test "size, class and other attributes" do
    rest = %{form: "edit-row", "phx-change": "due", "aria-label": "Day"}
    doc = parse(id: "due", size: "sm", class: "wide", rest: rest)

    assert Floki.attribute(doc, "#due-picker", "data-size") == ["sm"]
    assert Floki.attribute(doc, "#due-picker", "class") == ["lui-field wide"]
    assert Floki.attribute(doc, "#due", "form") == ["edit-row"]
    assert Floki.attribute(doc, "#due", "phx-change") == ["due"]
    assert Floki.attribute(doc, "[role=group]", "aria-label") == ["Day"]
  end

  describe "date_range_picker/1" do
    defp range(assigns) do
      form = to_form(%{"from" => "2026-01-05", "to" => ~D[2026-01-09]}, as: :trip)
      parse(&date_range_picker/1, [start_field: form[:from], end_field: form[:to]] ++ assigns)
    end

    test "is a named group of two fields with one calendar" do
      doc =
        range(
          id: "trip",
          label: "Trip",
          min: ~D[2026-01-01],
          max: "2026-01-31",
          week_start: 1,
          size: "sm",
          separator: "until",
          format: "dd.mm.yyyy",
          class: "wide"
        )

      assert Floki.attribute(doc, "input[name]", "name") == ["trip[from]", "trip[to]"]
      assert Floki.attribute(doc, "input[name]", "value") == ["2026-01-05", "2026-01-09"]
      assert Floki.attribute(doc, "#trip", "aria-label") == ["Trip"]
      assert Floki.attribute(doc, "#trip", "phx-hook") == ["LanternPicker"]
      assert Floki.attribute(doc, "#trip", "data-size") == ["sm"]
      assert Floki.attribute(doc, "#trip", "class") == ["lui-field wide"]
      assert Floki.attribute(doc, "label", "for") == ["trip_from"]
      assert Floki.attribute(doc, ".lui-dtf", "aria-label") == ["First day", "Last day"]
      assert length(Floki.find(doc, "[data-part=toggle]")) == 1
      assert doc |> Floki.find("[role=spinbutton]") |> hd() |> Floki.attribute("value") == ["05"]
      assert doc |> Floki.find(".lui-date-range-sep") |> Floki.text() == "until"

      assert Floki.attribute(doc, "[role=dialog]", "id") == ["trip-calendar"]
      assert Floki.attribute(doc, "[role=dialog]", "data-min") == ["2026-01-01"]
      assert Floki.attribute(doc, "[role=dialog]", "data-max") == ["2026-01-31"]
      assert Floki.attribute(doc, "[role=dialog]", "data-week-start") == ["1"]
      assert Floki.find(doc, "[role=dialog][data-range]") != []
      assert Floki.find(parse(id: "due"), "[data-range]") == []
    end

    test "without an id it takes one from the start field, and without a separator says to" do
      doc = range([])
      assert Floki.attribute(doc, "[phx-hook=LanternPicker]", "id") == ["trip_from-period"]
      assert doc |> Floki.find(".lui-date-range-sep") |> Floki.text() == "to"
    end

    test "each field has its own errors" do
      errors = [to: {"is before the start", []}]
      form = to_form(%{"from" => "2026-01-05", "to" => "2026-01-01"}, as: :trip, errors: errors)
      doc = parse(&date_range_picker/1, start_field: form[:from], end_field: form[:to])

      assert Floki.attribute(doc, "[aria-invalid]", "aria-label") == ["Last day"]
      assert Floki.attribute(doc, "[aria-invalid]", "aria-describedby") == ["trip_to-error"]
      assert doc |> Floki.find("#trip_to-error") |> Floki.text() =~ "is before the start"
      assert Floki.find(doc, "#trip_from-error") == []
    end

    test "disabled reaches both and the calendar" do
      doc = range(disabled: true)
      assert Floki.find(doc, "input:not([disabled]), button:not([disabled])") == []
    end
  end

  for {name, %{attrs: attrs}} <- DatePicker.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global do
    test "#{name} renders with #{attr}={nil}" do
      form = to_form(%{}, as: :trip)

      base =
        if unquote(name) == :date_range_picker, do: [start_field: form[:a], end_field: form[:b]]

      html =
        render_component(&(DatePicker.unquote(name) / 1), [{unquote(attr), nil} | base || []])

      assert html =~ "spinbutton"
    end
  end

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket), do: {:ok, assign(socket, disabled: false, day: nil)}
    def handle_event("tick", _params, socket), do: {:noreply, assign(socket, disabled: true)}
    def handle_event("save", params, socket), do: {:noreply, assign(socket, day: params["day"])}

    def render(assigns) do
      ~H"""
      <button phx-click="tick">Tick</button>
      <.date_picker disabled={@disabled} /><.date_picker disabled={@disabled} />
      <.datetime_field disabled={@disabled} /><.datetime_field disabled={@disabled} />
      <.calendar min={@disabled && "2026-01-01"} /><.calendar min={@disabled && "2026-01-01"} />
      <form id="day-form" phx-change="save"><.date_picker name="day" value={@day} /></form>
      <p>{@day}</p>
      """
    end
  end

  test "without an id each gets its own, which survives a patch" do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    ids = &(&1 |> Floki.parse_document!() |> Floki.attribute("[id^=lui-]", "id"))
    before = ids.(html)

    assert length(before) == length(Enum.uniq(before))
    assert length(before) > 12
    assert view |> element("button", "Tick") |> render_click() |> ids.() == before
  end

  test "the value takes part in the form of a LiveView" do
    {:ok, view, _} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    html = view |> element("form") |> render_change(%{day: "2026-12-24"})
    assert html =~ "<p>2026-12-24</p>"
    assert html =~ ~s(name="day" value="2026-12-24")
  end
end
