defmodule LanternUI.Charts.Plot do
  @moduledoc false
  # Turns the attributes of `time_series_chart/1` into the numbers its template draws. Every
  # position is a share of the plot, from 0 to 10000 and from the top left, so the browser fits
  # the chart to any size and nothing is measured.

  alias LanternUI.Charts.{Format, Geometry}

  # Ecto brings Decimal; an app without it has no Decimal to chart.
  @compile {:no_warn_undefined, Decimal}

  @palette for i <- 1..6, do: "var(--lantern-chart-#{i})"
  @most_ticks 6
  @most_categories 12

  @doc """
  Everything the template draws: the plot, with a row of the table for each x. Nil without a value.
  """
  def chart(series, visible, comparison, layout, opts) do
    data = data(series, visible, comparison)

    if Enum.any?(data.series, fn %{ys: ys} -> Enum.any?(ys, &is_number/1) end) do
      plot = plot(data, layout, opts)
      Map.merge(plot, %{kind: data.kind, rows: rows(data, plot, opts)})
    end
  end

  # ── The series: one list of x values, and for each series a y for every x ────────────────────

  # `%{kind, xs, series}`. A series has its `ys` in the order of `xs`: a number, `nil` where the
  # line is broken, or `:none` where the series says nothing.
  defp data(series, visible, comparison) do
    visible = visible && MapSet.new(visible)
    shown? = &(is_nil(visible) or MapSet.member?(visible, &1.id))
    # Colored before the hidden ones leave, so that hiding a series does not repaint the others.
    series = series |> normalize() |> Enum.filter(shown?)
    ids = MapSet.new(series, & &1.id)

    comparison =
      for {item, i} <- comparison |> normalize() |> Enum.with_index(length(series)),
          shown?.(item) do
        key = if item.id in ids, do: "comparison:#{item.id}:#{i}", else: item.key
        %{item | key: key, color: "var(--lantern-fg-muted)", comparison?: true}
      end

    all = series ++ comparison
    kind = kind(all)
    primary = Enum.flat_map(series, & &1.points)
    points = if primary == [], do: Enum.flat_map(comparison, & &1.points), else: primary
    xs = for {{_, x}, _, _} <- points, do: x
    xs = if kind == :category, do: Enum.uniq(xs), else: :lists.usort(xs)

    %{kind: kind, xs: xs, series: Enum.map(all, &align(&1, xs))}
  end

  defp normalize(series) do
    series
    |> Enum.with_index()
    |> Enum.map(fn {item, i} ->
      id = get(item, :id) || "series-#{i}"

      %{
        id: id,
        key: to_string(id),
        label: to_string(get(item, :label) || id),
        color: color(get(item, :color)) || Enum.at(@palette, rem(i, length(@palette))),
        comparison?: false,
        points: for(point <- get(item, :points) || [], x?(point), do: point(point))
      }
    end)
    |> Enum.uniq_by(& &1.id)
  end

  # A point whose `x` is nil, such as a row without a date, has no place in the chart.
  defp x?(%{x: nil}), do: false
  defp x?(%{"x" => nil}), do: false
  defp x?(_), do: true

  # `{{kind, x}, y, x as the caller wrote it}`. A `y` of nil breaks the line.
  defp point(point) do
    x = get(point, :x)

    with {_, _} = key <- x(x), true <- given?(point), {:ok, y} <- number(get(point, :y)) do
      {key, y, x}
    else
      _ ->
        raise ArgumentError,
              "a point of a time_series_chart has an `x` that is a date, a time, a number or text, " <>
                "and a `y` that is a number (at most 1.0e15) or nil, got: #{inspect(point)}"
    end
  end

  defp given?(point), do: is_map_key(point, :y) or is_map_key(point, "y")

  defp number(nil), do: {:ok, nil}
  defp number(y) when is_number(y) and abs(y) <= 1.0e15, do: {:ok, y}
  defp number(%{__struct__: Decimal} = y), do: y |> Decimal.to_float() |> number()
  defp number(_), do: :error

  defp x(%Date{} = date), do: {:time, (Date.to_gregorian_days(date) - 719_528) * 86_400_000_000}
  defp x(%DateTime{} = time), do: {:time, DateTime.to_unix(time, :microsecond)}
  defp x(%NaiveDateTime{} = time), do: time |> DateTime.from_naive!("Etc/UTC") |> x()
  defp x(x) when is_number(x) and abs(x) <= 1.0e15, do: {:number, x}

  defp x(<<digit, _::binary>> = text) when digit in ?0..?9 do
    with {:error, _} <- Date.from_iso8601(text),
         {:error, _} <- DateTime.from_iso8601(text),
         {:error, _} <- NaiveDateTime.from_iso8601(text) do
      {:category, text}
    else
      {:ok, time} -> x(time)
      {:ok, time, _offset} -> x(time)
    end
  end

  defp x(text) when is_binary(text), do: {:category, text}
  defp x(_), do: nil

  defp kind(series) do
    kinds = for %{points: points} <- series, {{kind, _}, _, _} <- points, uniq: true, do: kind

    case kinds do
      [] ->
        nil

      [kind] ->
        kind

      kinds ->
        names = %{time: "dates or times", number: "numbers", category: "category strings"}

        raise ArgumentError,
              "the x values of a time_series_chart are of one kind, and these are mixed: " <>
                Enum.map_join(kinds, ", ", &names[&1])
    end
  end

  # The first of two points at the same x counts.
  defp align(%{points: points} = item, xs) do
    ys =
      if Enum.map(points, fn {{_, x}, _, _} -> x end) == xs do
        Enum.map(points, &elem(&1, 1))
      else
        by_x = for {{_, x}, y, _} <- Enum.reverse(points), into: %{}, do: {x, y}
        Enum.map(xs, &Map.get(by_x, &1, :none))
      end

    Map.put(item, :ys, ys)
  end

  # A color goes into a style attribute: nothing that could end the declaration or load a file.
  defp color(color) when is_binary(color) do
    if color =~ ~r/\A[\w#(),.%\/\s-]+\z/ and not (color =~ ~r/url/i), do: color
  end

  defp color(_), do: nil

  # Maps may have string keys, for instance from JSON.
  defp get(map, key) when is_map(map), do: Map.get(map, key, Map.get(map, Atom.to_string(key)))
  defp get(_, _), do: nil

  # ── What the table, the tooltip and the events say ───────────────────────────────────────────

  # `%{label, values, at, event}` for each x: the formatted value of each series, and in a stack
  # their total. `at` says to the hook where they are in the plot, `"x,y,y"`, with nothing for a
  # missing value. `event` is what `on_select` and `on_hover` send, as JSON: `[x, y, y]`.
  defp rows(%{series: series} = data, plot, %{value_format: value_format} = opts) do
    format = &if(is_number(&1), do: Format.value(&1, value_format), else: "—")
    ys = for %{ys: ys} <- series, do: ys
    ends = for %{ends: ends} <- plot.groups, do: ends
    parts = for %{comparison?: false, ys: ys} <- series, do: ys

    values = Enum.map(ys, fn ys -> Enum.map(ys, format) end)
    totals = if plot.total?, do: [Enum.zip_with(parts, &format.(total(&1)))], else: []

    [
      Format.labels(data.kind, data.xs),
      Enum.zip_with(values ++ totals, & &1),
      Enum.zip_with([plot.at | ends], &Enum.join(&1, ",")),
      if(opts.events?, do: events(data, ys), else: Enum.map(data.xs, fn _ -> nil end))
    ]
    |> Enum.zip_with(fn [label, values, at, event] ->
      %{label: label, values: values, at: at, event: event}
    end)
  end

  defp total(ys) do
    numbers = Enum.filter(ys, &is_number/1)
    if numbers != [], do: Enum.sum(numbers)
  end

  defp events(%{series: series, xs: xs}, ys) do
    given =
      for %{points: points} <- Enum.reverse(series),
          {{_, x}, _, given} <- Enum.reverse(points),
          into: %{},
          do: {x, given}

    Enum.zip_with([xs | ys], fn [x | ys] ->
      Jason.encode!([given[x] | Enum.map(ys, &if(is_number(&1), do: &1))])
    end)
  end

  # ── The plot ─────────────────────────────────────────────────────────────────────────────────

  # Positions of everything in the plot. `layout` is `"line"`, `"points"`, `"stacked_area"`, `"bar"`
  # or `"stacked_bar"`.
  defp plot(%{xs: xs} = data, layout, opts) do
    stacked? = String.starts_with?(layout, "stacked")
    bars? = layout in ~w(bar stacked_bar)
    horizontal? = bars? and opts.horizontal?
    hero? = opts.hero?
    bands? = bars? or data.kind == :category
    count = length(xs)
    at = if bands?, do: bands(count), else: along(xs)

    spans = spans(data.series, stacked?)

    references =
      for %{value: value} = line when is_number(value) <- opts.reference_lines, do: line

    # The parts of a stack only compare from zero.
    opts = %{opts | fit?: opts.fit? and not stacked?}
    {low, high, ticks} = axis(spans, Enum.map(references, & &1.value), opts)

    # Up is down in SVG.
    value = fn y ->
      position = Geometry.scale(y, low, high)
      if horizontal?, do: position, else: 10_000 - position
    end

    zero = 0 |> max(low) |> min(high) |> value.()
    parts = Enum.count(spans, &(not &1.comparison?))
    highlight = opts.highlight && position(%{x: opts.highlight}, data, at, bands?)

    marks = %{
      at: at,
      value: value,
      zero: zero,
      horizontal?: horizontal?,
      highlight: highlight && elem(highlight, 1)
    }

    %{
      horizontal?: horizontal?,
      at: at,
      band: if(bars?, do: 10_000 / count),
      side_by_side: if(layout == "bar", do: parts, else: 1),
      stacked_from: if(stacked?, do: zero),
      total?: stacked? and parts > 1,
      zero:
        if(low <= 0 and high >= 0 and not (hero? and low < 0 and min_y(spans) >= 0), do: zero),
      grid: Enum.map(ticks, value),
      value_ticks: Enum.zip(Format.ticks(ticks, opts.value_format), Enum.map(ticks, value)),
      x_ticks: x_ticks(data, at, bands?),
      groups: groups(spans, layout, marks, opts),
      references:
        for(
          line <- references,
          do:
            {line[:label], hd(Format.exact([line.value], opts.value_format)), value.(line.value)}
        ),
      annotations:
        for(
          note <- opts.annotations,
          {x, position} <- [position(note, data, at, bands?)],
          do: {note[:label], hd(Format.labels(data.kind, [x])), position}
        )
    }
  end

  @doc "Characters that a label under the plot needs. A long name is cut off after some of them."
  def room(%{kind: kind, horizontal?: horizontal?}, ticks) do
    # A `value_format` may return more than text, whose length nobody knows.
    longest =
      ticks
      |> Enum.map(fn {x, _} -> if is_binary(x), do: String.length(x), else: 6 end)
      |> Enum.max(&>=/2, fn -> 0 end)

    1 + if(kind == :category and not horizontal?, do: min(longest, 8), else: longest)
  end

  defp bands(count), do: for(i <- 1..count//1, do: round((i - 0.5) / count * 10_000))

  defp along(xs) do
    {first, last} = {hd(xs), List.last(xs)}
    Enum.map(xs, &Geometry.scale(&1, first, last))
  end

  # Each series with the `{from, to}` it covers at every x. A layer of a stack starts where the
  # ones before it ended: `tops` is `{above zero, below zero}`, because each side has its own.
  defp spans(series, stacked?) do
    {series, _} =
      Enum.map_reduce(series, nil, fn item, tops ->
        if stacked? and not item.comparison? do
          tops = tops || Enum.map(item.ys, fn _ -> {0, 0} end)
          {spans, next} = item.ys |> Enum.zip_with(tops, &stack/2) |> Enum.unzip()
          {Map.merge(item, %{spans: spans, tops: tops}), next}
        else
          spans = Enum.map(item.ys, &if(is_number(&1), do: {0, &1}, else: &1))
          {Map.put(item, :spans, spans), tops}
        end
      end)

    series
  end

  # Nothing counts as zero.
  defp stack(y, {up, down}) when is_number(y) and y < 0, do: {{down, down + y}, {up, down + y}}
  defp stack(y, {up, down}) when is_number(y), do: {{up, up + y}, {up + y, down}}
  defp stack(_, {up, _} = tops), do: {{up, up}, tops}

  defp ends(series), do: for(%{spans: spans} <- series, {_, y} <- spans, do: y)
  defp min_y(series), do: series |> ends() |> Enum.min()

  defp axis(series, references, opts) do
    ys = ends(series) ++ references
    {low, high} = Enum.min_max(ys)

    cond do
      opts.hero? ->
        {low, high} = hero(low, high)
        {low, high, []}

      true ->
        {low, high} = if opts.fit?, do: {low, high}, else: {min(low, 0), max(high, 0)}
        ticks = Geometry.nice_ticks(low, high, 5, integer: Enum.all?(ys, &is_integer/1))
        {hd(ticks), List.last(ticks), ticks}
    end
  end

  # Room above and below the line, and more below: the fill runs off the bottom of the plot.
  defp hero(low, high) do
    pad = max((high - low) * 0.14, 0.5)
    low = if low < 0, do: low - pad, else: max(low - pad, 0)
    high = max(high + pad, low + 1)
    {low - (high - low) * 0.55, high}
  end

  defp x_ticks(%{kind: kind, xs: xs}, at, true) do
    step = ceil(length(xs) / if(kind == :category, do: @most_categories, else: @most_ticks))
    kind |> Format.labels(xs, :short) |> Enum.zip(at) |> Enum.take_every(step)
  end

  # Between the first and the last x at even, round steps, whether or not there is a point.
  defp x_ticks(%{kind: kind, xs: xs}, _at, false) do
    {first, last} = {hd(xs), List.last(xs)}

    for {label, x} <- Format.scale(kind, xs, @most_ticks),
        do: {label, Geometry.scale(x, first, last)}
  end

  # A note on a scale may lie between two points. A bar or a category has to be there.
  defp position(note, data, at, bands?) do
    with {kind, x} when kind == data.kind <- x(note[:x]) do
      {first, last} = {hd(data.xs), List.last(data.xs)}

      cond do
        bands? -> data.xs |> Enum.zip(at) |> List.keyfind(x, 0)
        x >= first and x <= last -> {x, Geometry.scale(x, first, last)}
        true -> nil
      end
    else
      _ -> nil
    end
  end

  # ── The marks of each series ─────────────────────────────────────────────────────────────────

  defp groups(series, layout, marks, opts) do
    {primary, comparison} = Enum.split_with(series, &(not &1.comparison?))

    drawn =
      for {item, i} <- Enum.with_index(primary) do
        case layout do
          "stacked_area" -> %{paths: areas(item, marks)}
          "bar" -> %{bars: bars(item.spans, marks), bar: i}
          "stacked_bar" -> %{bars: bars(item.spans, marks)}
          "points" -> %{dots: dots(item.spans, marks)}
          "line" -> lines(item.spans, marks, opts.curve, opts.glyphs?)
        end
      end

    empty = %{comparison?: false, runs: [], paths: [], bars: [], bar: nil, dots: []}

    compared =
      for item <- comparison, do: %{comparison?: true, paths: plain(item.spans, marks, opts)}

    for {item, own} <- Enum.zip(primary ++ comparison, drawn ++ compared),
        do: empty |> Map.merge(own) |> named(item, marks)
  end

  # `ends` is where the value of each x is, for the hook, and nil where there is none.
  defp named(group, item, marks) do
    ends = Enum.zip_with(item.ys, item.spans, &if(is_number(&1), do: marks.value.(elem(&2, 1))))
    Map.merge(group, %{key: item.key, label: item.label, color: item.color, ends: ends})
  end

  # Lists of neighbouring points: a nil breaks the line, a missing x does not.
  defp split(spans, %{at: at, value: value}) do
    at
    |> Enum.zip(spans)
    |> Enum.reject(&match?({_, :none}, &1))
    |> Enum.chunk_by(&match?({_, nil}, &1))
    |> Enum.reject(&match?([{_, nil} | _], &1))
    |> Enum.map(fn run -> for {at, {_, y}} <- run, do: {at, value.(y)} end)
  end

  # A line and the area under it are one path. It goes down to zero beyond both ends of the line,
  # where the box around it cuts it off: the stroke of those sides is never seen.
  defp lines(spans, marks, curve, glyphs? \\ false) do
    runs = split(spans, marks)

    %{
      runs:
        for [{first, _}, _ | _] = run <- runs do
          {last, _} = List.last(run)
          d = IO.iodata_to_binary(closed(run, marks.zero, curve))
          %{x: first, width: last - first, d: d}
        end,
      dots: if(glyphs?, do: Enum.concat(runs), else: for([dot] <- runs, do: dot))
    }
  end

  @doc """
  The lines and dots of a sparkline. A nil keeps its place and breaks the line, as in a chart. The
  last dot is where the numbers end. Nil when there are none.
  """
  def sparkline(values) do
    ys = trend(values)
    ys = if match?([_], ys), do: ys ++ ys, else: ys
    numbers = Enum.reject(ys, &is_nil/1)

    if numbers != [] do
      {low, high} = Enum.min_max(numbers)
      # Kept off the edges, where half of the stroke would be cut off.
      value = &round(9000 - 0.8 * Geometry.scale(&1, low, high))
      at = along(Enum.to_list(1..length(ys)))

      drawn =
        lines(Enum.map(ys, &(&1 && {0, &1})), %{at: at, value: value, zero: 10_000}, "monotone")

      {last, y} = at |> Enum.zip(ys) |> Enum.reject(&match?({_, nil}, &1)) |> List.last()
      %{drawn | dots: Enum.uniq(drawn.dots ++ [{last, value.(y)}])}
    end
  end

  @doc """
  The bars of a sparkline as `{x, y, width, height}`, from zero. A zero keeps a height of 0, a nil
  has no bar. Nil when there are no numbers.
  """
  def sparkbars(values) do
    ys = trend(values)
    numbers = Enum.reject(ys, &is_nil/1)

    if numbers != [] do
      {low, high} = Enum.min_max([0 | numbers])
      scale = &Geometry.scale(&1, low, if(high == low, do: low + 1, else: high))
      step = 10_000 / length(ys)
      zero = scale.(0)

      for {y, i} <- Enum.with_index(ys), y do
        top = scale.(y)
        {(i + 0.15) * step, 10_000 - max(top, zero), 0.7 * step, abs(top - zero)}
      end
    end
  end

  defp trend(values) do
    for value <- values do
      case number(value) do
        {:ok, y} ->
          y

        :error ->
          raise ArgumentError, "a sparkline draws numbers and nil, got: #{inspect(value)}"
      end
    end
  end

  defp closed([{first, y} | _] = points, zero, curve) do
    {last, _} = List.last(points)
    start = "M#{round(first) - 200} #{zero}V#{round(y)}H#{round(first)}"
    [start, Geometry.curve(points, curve), "H#{round(last) + 200}V#{zero}"]
  end

  defp plain(spans, marks, opts) do
    for run <- split(spans, marks) do
      run = if marks.horizontal?, do: Enum.map(run, fn {x, y} -> {y, x} end), else: run
      curve = if marks.horizontal?, do: "linear", else: opts.curve
      IO.iodata_to_binary([?M, Geometry.pair(hd(run)), Geometry.curve(run, curve)])
    end
  end

  # What a layer has above zero and what it has below. Both start at zero: the template draws the
  # first layer last, over the ones that start where it ends. The edges are straight, because a
  # curve could take one layer through the next.
  defp areas(%{ys: ys, tops: tops}, %{at: at, value: value, zero: zero}) do
    for {side, clamp} <- [{0, &max/2}, {1, &min/2}],
        Enum.any?(ys, &(is_number(&1) and clamp.(&1, 0) != 0)) do
      points =
        for {at, y, top} <- Enum.zip([at, ys, tops]),
            do: {at, value.(elem(top, side) + clamp.(y_or_zero(y), 0))}

      line = Geometry.curve([nil | points], "linear")
      IO.iodata_to_binary("M#{hd(at)} #{zero}#{line}L#{List.last(at)} #{zero}Z")
    end
  end

  defp y_or_zero(y), do: if(is_number(y), do: y, else: 0)

  defp dots(spans, marks), do: spans |> split(marks) |> Enum.concat()

  # The middle of each bar, and its box along the values, in percent. The CSS gives it a thickness.
  defp bars(spans, %{at: at, value: value, horizontal?: horizontal?, highlight: highlight}) do
    {start, length} = if horizontal?, do: {:x, :width}, else: {:y, :height}

    for {at, {from, to}} when from != to <- Enum.zip(at, spans) do
      [low, high] = Enum.sort([value.(from), value.(to)])
      # At least a hairline, so that a small value is not mistaken for none.
      {percent(at),
       [
         {start, percent(low)},
         {length, percent(max(high - low, 20))},
         {"data-highlight", at == highlight}
       ]}
    end
  end

  @doc "A position as CSS and SVG take it: `12.34%`."
  def percent(position), do: "#{Float.round(position / 100, 2)}%"
end
