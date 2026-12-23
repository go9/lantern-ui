defmodule LanternUI.Charts.Geometry do
  @moduledoc false
  # The arithmetic of the charts: scales, round axis values and SVG path commands. Numbers in,
  # numbers and strings out.

  # Positions are whole numbers from 0 to 10000: short in the page, and finer than a pixel.
  @size 10_000

  @doc "Position of `value` between `low` and `high`. In the middle when those are the same."
  def scale(_value, same, same), do: div(@size, 2)
  def scale(value, low, high), do: round((value - low) / (high - low) * @size)

  @doc """
  Round axis values that cover `low` to `high`, about `count` of them. The first and the last are
  the ends of the axis.

  A flat range is widened, but not below zero when the data is not. With `integer: true` no value
  falls between two whole numbers.
  """
  def nice_ticks(low, high, count, opts \\ []) do
    {low, high} = widen(low, high)
    step = nice((high - low) / (count - 1))
    step = if opts[:integer], do: max(step, 1), else: step

    # Without the noise of a float (0.30000000000000004), and whole when it is.
    decimals = (1 - floor(:math.log10(step))) |> max(0) |> min(15)

    for i <- floor(steps(low, step))..ceil(steps(high, step)) do
      rounded = Float.round(i * step * 1.0, decimals)
      if rounded == trunc(rounded), do: trunc(rounded), else: rounded
    end
  end

  # 0.7 / 0.1 is 6.999…, which would add an empty step to the axis.
  defp steps(value, step), do: Float.round(value / step, 9)

  defp widen(low, high) when low < high, do: {low, high}

  defp widen(same, _) do
    pad = max(abs(same) * 0.05, 1)
    {if(same >= 0, do: max(same - pad, 0), else: same - pad), same + pad}
  end

  # The nearest of 1, 2 and 5 times a power of ten.
  defp nice(step) do
    power = :math.pow(10, floor(:math.log10(step)))
    fraction = step / power

    power *
      cond do
        fraction < 1.5 -> 1
        fraction < 3 -> 2
        fraction < 7 -> 5
        true -> 10
      end
  end

  @doc "Path commands from the first point to the last, which leave out the move to the first."
  def curve(points, "monotone") when length(points) > 2, do: monotone(points)
  def curve(points, "cardinal"), do: cardinal(points)

  def curve([_ | rest] = points, "step") do
    for {{x1, _}, {x2, y2}} <- Enum.zip(points, rest),
        do: [?H, int((x1 + x2) / 2), ?V, int(y2), ?H, int(x2)]
  end

  def curve([_ | rest], _linear), do: for({x, y} <- rest, do: [?L, int(x), 32, int(y)])

  defp cardinal([first | rest] = points) do
    from = [first | points]
    to = Enum.drop(rest, 1) ++ [List.last(points)]

    [from, points, rest, to]
    |> Enum.zip()
    |> Enum.map(fn {{x0, y0}, {x1, y1}, {x2, y2}, {x3, y3}} ->
      bezier(
        {x1 + (x2 - x0) / 6, y1 + (y2 - y0) / 6},
        {x2 - (x3 - x1) / 6, y2 - (y3 - y1) / 6},
        {x2, y2}
      )
    end)
  end

  # Fritsch-Carlson: the curve never goes above or below the two points it is between.
  defp monotone([_ | rest] = points) do
    pieces =
      for {{x1, y1}, {x2, y2}} <- Enum.zip(points, rest), do: {x2 - x1, (y2 - y1) / (x2 - x1)}

    inner = pieces |> Enum.zip(tl(pieces)) |> Enum.map(&tangent/1)
    {_, first} = hd(pieces)
    {_, last} = List.last(pieces)
    tangents = [first | inner] ++ [last]

    [points, rest, tangents, tl(tangents)]
    |> Enum.zip()
    |> Enum.map(fn {{x1, y1}, {x2, y2}, t1, t2} ->
      third = (x2 - x1) / 3
      bezier({x1 + third, y1 + t1 * third}, {x2 - third, y2 - t2 * third}, {x2, y2})
    end)
  end

  defp tangent({{_, slope1}, {_, slope2}}) when slope1 * slope2 <= 0, do: 0

  defp tangent({{width1, slope1}, {width2, slope2}}) do
    w1 = 2 * width2 + width1
    w2 = width2 + 2 * width1
    (w1 + w2) / (w1 / slope1 + w2 / slope2)
  end

  defp bezier(control1, control2, point),
    do: [?C, Enum.map_intersperse([control1, control2, point], 32, &pair/1)]

  @doc "`x y`, as in a path."
  def pair({x, y}), do: [int(x), 32, int(y)]

  defp int(value), do: value |> round() |> Integer.to_string()
end
