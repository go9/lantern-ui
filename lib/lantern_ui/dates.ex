defmodule LanternUI.Dates do
  @moduledoc false
  # What the date components share: the order of a date, the clock, words in other languages.
  # The settings are documented in `LanternUI.Components.DatePicker`.

  @default "mm/dd/yyyy 12h"
  @keys %{"mm" => :month, "dd" => :day, "yyyy" => :year}

  @months ~w(January February March April May June July August September October November December)
  @days ~w(Sunday Monday Tuesday Wednesday Thursday Friday Saturday)
  @short_days ~w(Su Mo Tu We Th Fr Sa)

  @title "%B %Y"
  @day "%A, %B %-d, %Y"

  # The browser has the English ones: `WORDS` in assets/js/hooks/dates.js.
  @words %{
    field: ["empty", "Fill in every part, or clear the field."],
    calendar:
      @months ++
        @days ++
        @short_days ++
        [@title, @day, "Previous month", "Next month", "month", "year", "Today"]
  }

  @doc """
  The parts of a date with the text before each, and the clock, 12 or 24. `text` is such as
  `"dd.mm.yyyy 24h"` or one half of it; the app's setting and the default fill in the other.
  """
  def format(text) do
    for text <- [@default, Application.get_env(:lantern_ui, :date_format), text],
        text != nil,
        reduce: %{} do
      format -> Map.merge(format, parse(text))
    end
  end

  defp parse(text) do
    key = "(mm|dd|yyyy)"
    between = "([^a-z0-9]+)"
    format = ~r/^(?:#{key}#{between}#{key}#{between}#{key}\.?)? ?(?:(12|24)h)?$/

    case Regex.run(format, text, capture: :all_but_first) do
      ["", _, _, _, _, clock] ->
        %{clock: String.to_integer(clock)}

      [a, before_b, b, before_c, c | clock] when a != b and b != c and a != c ->
        date = [{@keys[a], ""}, {@keys[b], before_b}, {@keys[c], before_c}]
        for hours <- clock, into: %{date: date}, do: {:clock, String.to_integer(hours)}

      _ ->
        raise ArgumentError,
              ~s(a date format is such as "mm/dd/yyyy 12h", "dd.mm.yyyy" or "24h", got: ) <>
                inspect(text)
    end
  end

  @doc "`text` in the language of the page."
  def translate(text) do
    case Application.get_env(:lantern_ui, :translate) do
      nil -> text
      {module, function} -> apply(module, function, [text])
    end
  end

  @doc "The words of the `:field` or the `:calendar` for the browser. English ones it has."
  def words(what) do
    if Application.get_env(:lantern_ui, :translate),
      do: Enum.map_join(@words[what], "|", &translate/1)
  end

  def month(date), do: translate(Enum.at(@months, date.month - 1))
  def month(date), do: translate(Enum.at(@months, date.month - 1))
  def title(date), do: strftime(date, @title)
  def day_name(date), do: strftime(date, @day)
  def week_days, do: Enum.map(@short_days, &translate/1)

  defp strftime(date, pattern) do
    Calendar.strftime(date, translate(pattern),
      month_names: &translate(Enum.at(@months, &1 - 1)),
      day_of_week_names: &translate(Enum.at(@days, rem(&1, 7)))
    )
  end

  @doc "The day of a date, a time stamp or ISO 8601 text. Anything else is `nil`."
  def to_date(%Date{} = date), do: date
  def to_date(%{year: _, month: _, day: _} = at), do: Date.new!(at.year, at.month, at.day)

  def to_date(text) when is_binary(text) do
    case Date.from_iso8601(String.slice(text, 0, 10)) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  def to_date(_), do: nil
end
