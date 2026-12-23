defmodule LanternUI.Charts.Format do
  @moduledoc false
  # The words and numbers on a chart. Times are shown in UTC.

  alias LanternUI.Money

  @months ~w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)
  @second 1_000_000
  @day 86_400 * @second
  # Steps of a time axis: parts of a day, days, then months.
  @times for minutes <- [1, 5, 15, 30, 60, 180, 360, 720], do: minutes * 60 * @second
  @days [1, 2, 3, 7, 14]
  @month_steps [1, 2, 3, 6, 12, 24, 60, 120, 240, 600, 1200]

  @doc "One value, by `:number`, `:currency` or a function of the caller."
  def value(value, format) when is_function(format, 1), do: format.(value)
  def value(value, :currency), do: currency(value, 2)
  def value(value, _number), do: number(value)

  @doc "The values of an axis, all with the same decimals: as many as the finest one needs."
  def ticks(values, :currency) do
    decimals = if Enum.all?(values, &is_integer/1), do: 0, else: 2
    Enum.map(values, &currency(&1, decimals))
  end

  def ticks(values, format) when is_function(format, 1), do: Enum.map(values, format)

  def ticks(values, _number) do
    whole? = fn decimals -> Enum.all?(values, &(&1 == Float.round(&1 * 1.0, decimals))) end
    decimals = Enum.find(0..9, 9, whole?)
    Enum.map(values, &number(&1, decimals))
  end

  defp currency(value, decimals) do
    "#{if value < 0, do: "-"}$#{amount(value, decimals)}"
  end

  defp number(value) when is_integer(value) and abs(value) < 1000, do: Integer.to_string(value)

  defp number(value) when value == trunc(value), do: number(value, 0)
  defp number(value) when abs(value) >= 0.1, do: number(value, 2)
  # Two digits that say something: 0.0034 and not 0.00.
  defp number(value), do: number(value, min(1 - floor(:math.log10(abs(value))), 9))

  defp number(value, decimals), do: "#{if value < 0, do: "-"}#{amount(value, decimals)}"

  defp amount(value, decimals) do
    text = :erlang.float_to_binary(abs(value) * 1.0, decimals: decimals)
    if abs(value) < 1000, do: text, else: Money.format(text, decimals: decimals)
  end

  @doc "The label of each x. `:short` is for an axis, and leaves out what the other labels repeat."
  def labels(kind, xs, length \\ :long)
  def labels(:number, xs, _), do: Enum.map(xs, &number/1)

  def labels(:time, xs, length) do
    whole_days? = Enum.all?(xs, &(rem(&1, @day) == 0))
    one_day? = List.last(xs) - hd(xs) < 2 * @day

    label =
      case {length, whole_days?} do
        {:short, false} when one_day? -> &clock/1
        {:short, _} -> &day(date(&1))
        {:long, true} -> &"#{day(date(&1))}, #{elem(date(&1), 0)}"
        {:long, false} -> &"#{day(date(&1))}, #{clock(&1)}"
      end

    Enum.map(xs, label)
  end

  def labels(_, xs, _), do: xs

  defp date(x), do: :calendar.gregorian_days_to_date(Integer.floor_div(x, @day) + 719_528)
  defp day({_, month, day}), do: "#{Enum.at(@months, month - 1)} #{day}"

  defp clock(x) do
    minutes = x |> Integer.mod(@day) |> div(60 * @second)
    "#{pad(div(minutes, 60))}:#{pad(rem(minutes, 60))}"
  end

  defp pad(n), do: n |> Integer.to_string() |> String.pad_leading(2, "0")

  @doc "Round places on a scale from `first` to `last`, at most `most` of them: `{label, x}`."
  def scale(kind, same, same, _), do: kind |> labels([same], :short) |> Enum.zip([same])

  def scale(:number, first, last, most) do
    ticks = LanternUI.Charts.Geometry.nice_ticks(first, last, most)
    for x <- ticks, x >= first, x <= last, do: {number(x), x}
  end

  def scale(:time, first, last, most) do
    span = last - first
    fits? = &(span / &1 <= most - 1)

    cond do
      step = Enum.find(@times, fits?) ->
        for x <- from(first, step)..last//step, do: {clock(x), x}

      step = Enum.find(@days, &fits?.(&1 * @day)) ->
        for x <- from(first, @day)..last//(step * @day), do: {day(date(x)), x}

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
      {year, month} = {div(month, 12), rem(month, 12)}
      label = if rem(step, 12) == 0, do: "#{year}", else: "#{Enum.at(@months, month)} #{year}"
      {label, (Date.to_gregorian_days(Date.new!(year, month + 1, 1)) - 719_528) * @day}
    end
  end
end
