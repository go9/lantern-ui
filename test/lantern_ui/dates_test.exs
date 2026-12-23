defmodule LanternUI.DatesTest do
  # The settings of the app are global.
  use ExUnit.Case, async: false

  use Phoenix.Component
  import LanternUI.Components.Calendar
  import LanternUI.Components.DatePicker
  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias LanternUI.Dates

  @german %{
    "February" => "Februar",
    "Tuesday" => "Dienstag",
    "Su" => "So",
    "%A, %B %-d, %Y" => "%A, %-d. %B %Y",
    "month" => "Monat",
    "Open calendar" => "Kalender öffnen",
    "Clear" => "Leeren",
    "empty" => "leer"
  }
  def german(text), do: Map.get(@german, text, text)

  setup do
    on_exit(fn ->
      for key <- [:date_format, :translate], do: Application.delete_env(:lantern_ui, key)
    end)
  end

  defp parse(component, assigns),
    do: component |> render_component(assigns) |> Floki.parse_fragment!()

  defp shown(assigns),
    do: (&date_time_picker/1) |> parse(assigns) |> Floki.attribute("[role=spinbutton]", "value")

  test "date_format is the format of the app, and `format` changes half of it" do
    at = ~N[2026-02-03 14:30:00]
    assert shown(value: at) == ~w(02 03 2026 02 30 PM)

    Application.put_env(:lantern_ui, :date_format, "dd.mm.yyyy 24h")
    assert shown(value: at) == ~w(03 02 2026 14 30)
    assert shown(value: at, format: "12h") == ~w(03 02 2026 02 30 PM)
    assert shown(value: at, format: "mm/dd/yyyy") == ~w(02 03 2026 14 30)
  end

  test "every text goes through `translate`, for the browser too" do
    english = parse(&calendar/1, selected: ~D[2026-02-03])
    assert Floki.attribute(english, ".lui-cal", "data-words") == []

    Application.put_env(:lantern_ui, :translate, {__MODULE__, :german})
    doc = parse(&calendar/1, selected: ~D[2026-02-03])

    assert Floki.attribute(doc, "[role=grid]", "aria-label") == ["Februar 2026"]
    assert doc |> Floki.find("[role=columnheader]") |> hd() |> Floki.text() == "So"

    assert Floki.attribute(doc, "[data-date='2026-02-03']", "aria-label") ==
             ["Dienstag, 3. Februar 2026"]

    assert [words] = Floki.attribute(doc, ".lui-cal", "data-words")
    assert words =~ "January|Februar|March"

    doc = parse(&date_picker/1, id: "due")
    assert Floki.attribute(doc, "[data-key=month]", "aria-label") == ["Monat"]
    assert Floki.attribute(doc, "[data-key=month]", "aria-valuetext") == ["leer"]
    assert Floki.attribute(doc, "[data-part=toggle]", "aria-label") == ["Kalender öffnen"]
    assert Floki.attribute(doc, "[data-part=clear]", "aria-label") == ["Leeren"]
    assert Floki.attribute(doc, "#due-fieldset", "data-words") |> hd() =~ "leer|"
    assert Floki.attribute(doc, "#due-calendar", "data-words") |> hd() =~ "Dienstag|"
  end

  test "the browser has the same English words" do
    Application.put_env(:lantern_ui, :translate, {Function, :identity})
    # The script splits its list over some lines.
    script = "assets/js/hooks/dates.js" |> File.read!() |> String.replace(~r/" \+\n *"/, "")
    for what <- [:field, :calendar], do: assert(script =~ Dates.words(what))
  end

  test "the documentation lists every text" do
    {:docs_v1, _, _, _, %{"en" => doc}, _, _} = Code.fetch_docs(LanternUI.Components.DatePicker)
    doc = String.replace(doc, ~r/\s+/, " ")

    Application.put_env(:lantern_ui, :translate, {Function, :identity})

    for what <- [:field, :calendar],
        word <- String.split(Dates.words(what), "|"),
        # The months and days are given as "January to December".
        not Regex.match?(
          ~r/^[A-Z][a-z]+(day|ber|ary)$|^(March|April|May|June|July|August|..)$/,
          word
        ),
        do: assert(doc =~ word, "#{word} is not in the list")
  end

  test "to_date takes dates, time stamps and text, and nothing else" do
    for value <- [
          ~D[2026-02-03],
          ~N[2026-02-03 10:00:00],
          ~U[2026-02-03 10:00:00Z],
          "2026-02-03",
          "2026-02-03T10:00"
        ],
        do: assert(Dates.to_date(value) == ~D[2026-02-03])

    for value <- [nil, "", "soon", "2026-02-31", 7], do: assert(Dates.to_date(value) == nil)
  end
end
