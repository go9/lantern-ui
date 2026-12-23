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

  # ── The series: one list of x values, and for each series a y for every x ────────────────────

  @doc """
  `%{kind, xs, series}`. A series has its `ys` in the order of `xs`: a number, `nil` where the
  line is broken, or `:none` where the series says nothing.
  """
  def data(series, visible, comparison) do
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

  def empty?(%{series: series}),
    do: not Enum.any?(series, fn %{ys: ys} -> Enum.any?(ys, &is_number/1) end)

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
        points: for(point <- get(item, :points) || [], point = point(point), do: point)
      }
    end)
    |> Enum.uniq_by(& &1.id)
  end

  # `{{kind, x}, y, x as the caller wrote it}`, or nil for a point that cannot be drawn.
  defp point(point) do
    x = get(point, :x)

    with {_, _} = key <- x(x), {:ok, y} <- y(point) do
      {key, y, x}
    else
      _ -> nil
    end
  end

  # A `y` of nil breaks the line. A point without a `y` is a mistake.
  defp y(%{y: y}), do: number(y)
  defp y(%{"y" => y}), do: number(y)
  defp y(_), do: :error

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

  @doc "A row for each x: its label, and the formatted value of each series."
  def rows(%{series: series} = data, value_format) do
    columns =
      for %{ys: ys} <- series,
          do: Enum.map(ys, &if(is_number(&1), do: Format.value(&1, value_format), else: "—"))

    labels = Format.labels(data.kind, data.xs)
    Enum.zip_with([labels | columns], fn [label | values] -> {label, values} end)
  end

  @doc "What `on_select` and `on_hover` send: the key of each series, and `[x, y, y, ...]` rows."
  def events(%{series: series, xs: xs}) do
    given =
      for %{points: points} <- Enum.reverse(series),
          {{_, x}, _, given} <- Enum.reverse(points),
          into: %{},
          do: {x, given}

    columns = for %{ys: ys} <- series, do: Enum.map(ys, &if(is_number(&1), do: &1))
    rows = Enum.zip_with([Enum.map(xs, &given[&1]) | columns], & &1)
    Jason.encode!(%{series: Enum.map(series, & &1.key), points: rows})
  end

  # ── The plot ─────────────────────────────────────────────────────────────────────────────────

  @doc """
  Positions of everything in the plot. `layout` is `"line"`, `"points"`, `"stacked_area"`, `"bar"`
  or `"stacked_bar"`.
  """
  def plot(%{xs: xs} = data, layout, opts) do
    bars? = layout in ~w(bar stacked_bar)
    horizontal? = bars? and opts.horizontal?
    hero? = opts.hero?
    bands? = bars? or data.kind == :category
    count = length(xs)
    at = if bands?, do: bands(count), else: along(xs)

    spans = spans(data.series, String.starts_with?(layout, "stacked"))

    references =
      for %{value: value} = line when is_number(value) <- opts.reference_lines, do: line

    {low, high, ticks} = axis(spans, Enum.map(references, & &1.value), opts)

    # Up is down in SVG.
    value = fn y ->
      position = Geometry.scale(y, low, high)
      if horizontal?, do: position, else: 10_000 - position
    end

    zero = 0 |> max(low) |> min(high) |> value.()
    marks = %{at: at, value: value, zero: zero, horizontal?: horizontal?, count: count}

    %{
      horizontal?: horizontal?,
      at: at,
      band: if(bars?, do: 10_000 / count),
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
            {line[:label], hd(Format.ticks([line.value], opts.value_format)), value.(line.value)}
        ),
      annotations:
        for(
          note <- opts.annotations,
          position = position(note, data, at, bands?),
          do: {note[:label], position}
        )
    }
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

    for {label, x} <- Format.scale(kind, first, last, @most_ticks),
        do: {label, Geometry.scale(x, first, last)}
  end

  # A note on a scale may lie between two points. A bar or a category has to be there.
  defp position(note, data, at, bands?) do
    with {kind, x} when kind == data.kind <- x(note[:x]) do
      {first, last} = {hd(data.xs), List.last(data.xs)}

      cond do
        bands? -> data.xs |> Enum.zip(at) |> Enum.find_value(fn {key, at} -> key == x && at end)
        x >= first and x <= last -> Geometry.scale(x, first, last)
        true -> nil
      end
    else
      _ -> nil
    end
  end

  # ── The marks of each series ─────────────────────────────────────────────────────────────────

  defp groups(series, layout, marks, opts) do
    {primary, comparison} = Enum.split_with(series, &(not &1.comparison?))
    wide = length(primary)

    drawn =
      for {item, i} <- Enum.with_index(primary) do
        case layout do
          "stacked_area" -> %{paths: areas(item, marks)}
          "bar" -> %{bars: bars(item.spans, i, wide, marks)}
          "stacked_bar" -> %{bars: bars(item.spans, 0, 1, marks)}
          "points" -> %{dots: dots(item.spans, marks)}
          "line" -> lines(item.spans, marks, opts)
        end
      end

    empty = %{comparison?: false, runs: [], paths: [], bars: [], dots: []}

    compared =
      for item <- comparison, do: %{comparison?: true, paths: plain(item.spans, marks, opts)}

    for {item, own} <- Enum.zip(primary ++ comparison, drawn ++ compared),
        do: empty |> Map.merge(own) |> named(item, marks)
  end

  # `ends` is where the value of each x is, for the hook, and nil where there is none.
  defp named(group, item, marks) do
    ends = Enum.zip_with(item.ys, item.spans, &if(is_number(&1), do: marks.value.(elem(&2, 1))))
    Map.merge(group, %{label: item.label, color: item.color, ends: ends})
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
  defp lines(spans, marks, opts) do
    runs = split(spans, marks)

    %{
      runs:
        for [{first, _}, _ | _] = run <- runs do
          {last, _} = List.last(run)
          d = IO.iodata_to_binary(closed(run, marks.zero, opts.curve))
          %{x: first, width: last - first, d: d}
        end,
      dots: if(opts.glyphs?, do: Enum.concat(runs), else: for([dot] <- runs, do: dot))
    }
  end

  @doc "A line through `numbers` with the area under it, and where it ends."
  def sparkline(numbers) do
    numbers = if match?([_], numbers), do: numbers ++ numbers, else: numbers
    {low, high} = Enum.min_max(numbers)
    # Kept off the edges, where half of the stroke would be cut off.
    ys = for y <- numbers, do: 9000 - 0.8 * Geometry.scale(y, low, high)
    last = length(ys) - 1
    points = for {y, i} <- Enum.with_index(ys), do: {i / last * 10_000, y}
    %{y: List.last(ys), d: IO.iodata_to_binary(closed(points, 10_000, "monotone"))}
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

  # A layer above zero and one below it, when it has them. The edges are straight: a curve could
  # take one layer through the next.
  defp areas(%{ys: ys, tops: tops}, %{at: at, value: value}) do
    for {side, clamp} <- [{0, &max/2}, {1, &min/2}],
        Enum.any?(ys, &(is_number(&1) and clamp.(&1, 0) != 0)) do
      points =
        for {at, y, top} <- Enum.zip([at, ys, tops]) do
          from = elem(top, side)
          {at, value.(from), value.(from + clamp.(if(is_number(y), do: y, else: 0), 0))}
        end

      upper = for {at, _, to} <- points, do: {at, to}
      lower = for {at, from, _} <- Enum.reverse(points), do: {at, from}
      path = [?M, Geometry.pair(hd(upper)), Geometry.curve(upper ++ lower, "linear"), ?Z]
      IO.iodata_to_binary(path)
    end
  end

  defp dots(spans, marks), do: spans |> split(marks) |> Enum.concat()

  # `{x, y, width, height}` in percent. Bars of one x stand side by side, or on each other.
  defp bars(spans, i, wide, %{at: at, value: value, count: count, horizontal?: horizontal?}) do
    width = 7000 / count / wide
    # A little air between neighbours.
    thick = if wide > 1, do: width * 0.92, else: width

    for {at, {from, to}} when from != to <- Enum.zip(at, spans) do
      along = at + (i + 0.5 - wide / 2) * width - thick / 2
      [low, high] = Enum.sort([value.(from), value.(to)])
      # At least a hairline, so that a small value is not mistaken for none.
      long = max(high - low, 20)
      box = if horizontal?, do: {low, along, long, thick}, else: {along, low, thick, long}
      box |> Tuple.to_list() |> Enum.map(&percent/1) |> List.to_tuple()
    end
  end

  @doc "A position as CSS and SVG take it: `12.34%`."
  def percent(position), do: "#{Float.round(position / 100, 2)}%"
end
