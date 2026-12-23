defmodule LanternUI.Charts.Format do
  @moduledoc false
  # The words and numbers on a chart. Times are shown in UTC.

  alias LanternUI.Money

  @months ~w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)
  @second 1_000_000
  @minute 60 * @second
  @day 86_400 * @second
  # Steps of a time axis: parts of a minute and of a day, days, then months.
  @times for seconds <- [1, 5, 15, 30, 60, 300, 900, 1800, 3600, 10_800, 21_600, 43_200],
             do: seconds * @second
  @days [1, 2, 3, 7, 14]
  @month_steps [1, 2, 3, 6, 12, 24, 60, 120, 240, 600, 1200]
  @units [{1.0e9, "B"}, {1.0e6, "M"}, {1.0e3, "k"}]

  @doc "One value, by `:number`, `:currency` or a function of the caller."
  def value(value, format) when is_function(format, 1), do: format.(value)
  def value(value, :currency), do: currency(value, 2)
  def value(value, _number), do: number(value)

  @doc "The values of an axis: short ones ($1.5k) when all of them are exact that way."
  def ticks(values, format) when is_function(format, 1), do: Enum.map(values, format)

  def ticks(values, format) do
    sign = if format == :currency, do: "$"

    if Enum.any?(values, &(abs(&1) >= 1000)) and Enum.all?(values, &short/1),
      do: Enum.map(values, &"#{if &1 < 0, do: "-"}#{sign}#{short(&1)}"),
      else: exact(values, format)
  end

  # `1.5k`, or nil when that takes more than two decimals.
  defp short(value) do
    value = abs(value)
    {size, unit} = Enum.find(@units, {1, ""}, fn {size, _} -> value >= size end)
    value = value / size
    decimals = Enum.find(0..2, &(value == Float.round(value, &1)))
    decimals && :erlang.float_to_binary(value, decimals: decimals) <> unit
  end

  @doc "All with the same decimals: as many as the finest one needs."
  def exact(values, format) when is_function(format, 1), do: Enum.map(values, format)

  def exact(values, :currency) do
    decimals = if Enum.all?(values, &is_integer/1), do: 0, else: 2
    Enum.map(values, &currency(&1, decimals))
  end

  def exact(values, _number) do
    whole? = fn decimals -> Enum.all?(values, &(&1 == Float.round(&1 * 1.0, decimals))) end
    decimals = Enum.find(0..15, 15, whole?)
    Enum.map(values, &number(&1, decimals))
  end

  defp currency(value, decimals) do
    "#{if value < 0, do: "-"}$#{amount(value, decimals)}"
  end

  defp number(value) when is_integer(value) and abs(value) < 1000, do: Integer.to_string(value)

  defp number(value) when value == trunc(value), do: number(value, 0)
  defp number(value) when abs(value) >= 0.1, do: number(value, 2)
  # Two digits that say something: 0.0034 and not 0.00.
  defp number(value), do: number(value, min(1 - floor(:math.log10(abs(value))), 15))

  defp number(value, decimals), do: "#{if value < 0, do: "-"}#{amount(value, decimals)}"

  defp amount(value, decimals) do
    text = :erlang.float_to_binary(abs(value) * 1.0, decimals: decimals)
    if abs(value) < 1000, do: text, else: Money.format(text, decimals: decimals)
  end

  @doc "The label of each x. `:short` is for an axis, and leaves out what the other labels repeat."
  def labels(kind, xs, length \\ :long)
  def labels(:number, xs, _), do: Enum.map(xs, &number/1)

  def labels(:time, xs, length) do
    {first, last} = {hd(xs), List.last(xs)}
    short? = length == :short and first != last
    # Without a year, days of two years would read the same.
    year? = last - first >= 365 * @day
    clock = clock(xs)

    label =
      cond do
        not whole_days?(xs) and short? and date(first) == date(last) -> clock
        not whole_days?(xs) -> &"#{day(&1, year?)}, #{clock.(&1)}"
        short? and Enum.all?(xs, &match?({_, 1, 1}, date(&1))) -> &"#{elem(date(&1), 0)}"
        short? and Enum.all?(xs, &match?({_, _, 1}, date(&1))) -> &month/1
        true -> &day(&1, year? or not short?)
      end

    Enum.map(xs, label)
  end

  def labels(_, xs, _), do: xs

  defp whole_days?(xs), do: Enum.all?(xs, &(rem(&1, @day) == 0))
  defp date(x), do: :calendar.gregorian_days_to_date(Integer.floor_div(x, @day) + 719_528)

  defp day(x, year? \\ false) do
    {year, month, day} = date(x)
    "#{Enum.at(@months, month - 1)} #{day}#{if year?, do: ", #{year}"}"
  end

  defp month(x) do
    {year, month, _} = date(x)
    "#{Enum.at(@months, month - 1)} #{year}"
  end

  # The time of day, with seconds when one of `xs` has them.
  defp clock(xs) do
    units = if Enum.all?(xs, &(rem(&1, @minute) == 0)), do: [3600, 60], else: [3600, 60, 1]

    fn x ->
      seconds = x |> Integer.mod(@day) |> div(@second)

      Enum.map_join(units, ":", fn unit ->
        limit = if unit == 3600, do: 24, else: 60
        seconds |> div(unit) |> rem(limit) |> Integer.to_string() |> String.pad_leading(2, "0")
      end)
    end
  end

  @doc "Round places on a scale over `xs`, at most `most` of them: `{label, x}`."
  def scale(kind, [x], _), do: kind |> labels([x], :short) |> Enum.zip([x])

  def scale(:number, xs, most) do
    {first, last} = {hd(xs), List.last(xs)}
    ticks = LanternUI.Charts.Geometry.nice_ticks(first, last, most)
    for x <- ticks, x >= first, x <= last, do: {number(x), x}
  end

  def scale(:time, xs, most) do
    {first, last} = {hd(xs), List.last(xs)}
    fits? = &((last - first) / &1 <= most - 1)

    cond do
      # Days have no time of day to show.
      step = !whole_days?(xs) && Enum.find(@times, fits?) ->
        clock = clock([step])
        days? = date(first) != date(last)

        for x <- from(first, step)..last//step,
            do: {if(days? and rem(x, @day) == 0, do: day(x), else: clock.(x)), x}

      step = Enum.find(@days, &fits?.(&1 * @day)) ->
        for x <- from(first, @day)..last//(step * @day), do: {day(x), x}

      true ->
        months(first, last, most)
    end
  end

  defp from(first, step), do: -Integer.floor_div(-first, step) * step

  # Months differ in length, so they are counted, from year 0.
  defp months(first, last, most) do
    {year, month, day} = date(first)
    from = year * 12 + month - if(day == 1, do: 1, else: 0)
    {year, month, _} = date(last)
    to = year * 12 + month - 1
    step = Enum.find(@month_steps, 2400, &((to - from) / &1 <= most - 1))

    for month <- from(from, step)..to//step do
      first = Date.new!(div(month, 12), rem(month, 12) + 1, 1)
      x = (Date.to_gregorian_days(first) - 719_528) * @day
      {if(rem(step, 12) == 0, do: "#{first.year}", else: month(x)), x}
    end
  end
end
