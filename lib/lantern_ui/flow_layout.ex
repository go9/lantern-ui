defmodule LanternUI.FlowLayout do
  @moduledoc false
  # Geometry of `flow_canvas/1`: where boxes go and how the lines run between them. A box is a
  # map with `id`, `x`, `y`, `w` and `h`; a line is `{source_id, target_id}`.

  @row_gap 40
  @sweeps [:left, :right, :left, :right, :left]

  @doc """
  Gives every box without a place an `x` and `y`: columns from left to right along the lines,
  with boxes that have no lines in a grid below. Works for any graph, cycles included. Boxes with
  a `column` stand in the column of that name instead, wherever their lines go.
  """
  def place(boxes, lines, column_gap \\ 96, direction \\ "right")

  def place(boxes, lines, gap, "down"),
    do: boxes |> Enum.map(&turn/1) |> place(lines, gap) |> Enum.map(&turn/1)

  def place(boxes, lines, column_gap, _right) do
    lines = for {source, target} <- Enum.uniq(lines), source != target, do: {source, target}
    named = boxes |> Enum.map(& &1[:column]) |> Enum.uniq()

    blocks =
      if named in [[], [nil]],
        do: blocks(boxes, lines, column_gap),
        else: [
          columns(boxes, lines, column_gap, &Enum.find_index(named, fn n -> n == &1[:column] end))
        ]

    {places, _bottom} =
      Enum.reduce(blocks, {%{}, 0}, fn block, {places, top} ->
        moved = Map.new(block, fn {box, x, y} -> {box.id, {x, y + top}} end)
        bottom = block |> Enum.map(fn {box, _x, y} -> y + box.h end) |> Enum.max()
        {Map.merge(places, moved), top + bottom + @row_gap}
      end)

    {fixed, free} = Enum.split_with(boxes, &(&1.x && &1.y))

    free =
      Enum.reduce(free, [], fn box, done ->
        {x, y} = places[box.id]
        [make_room(%{box | x: x, y: y}, fixed) | done]
      end)

    by_id = Map.new(fixed ++ free, &{&1.id, &1})
    Enum.map(boxes, &by_id[&1.id])
  end

  defp blocks(boxes, lines, column_gap) do
    joined = lines |> Enum.flat_map(&Tuple.to_list/1) |> MapSet.new()
    {graph, lone} = Enum.split_with(boxes, &(&1.id in joined))

    for(part <- parts(graph, lines), do: columns(part, lines, column_gap)) ++
      grid(lone, column_gap)
  end

  # From left to right becomes from top to bottom, and back.
  defp turn(box), do: %{box | x: box.y, y: box.x, w: box.h, h: box.w}

  # Down until it covers no box that has a place of its own.
  defp make_room(box, fixed) do
    case Enum.find(fixed, &overlap?(&1, box)) do
      nil -> box
      other -> make_room(%{box | y: round(other.y + other.h + @row_gap)}, fixed)
    end
  end

  defp overlap?(a, b),
    do: a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h

  # Splits a graph into the parts that hang together, in list order.
  defp parts([], _lines), do: []

  defp parts([first | _] = boxes, lines) do
    both = lines ++ for({source, target} <- lines, do: {target, source})
    found = reach([first.id], MapSet.new(), group(both))
    {part, rest} = Enum.split_with(boxes, &(&1.id in found))
    [part | parts(rest, lines)]
  end

  defp reach([], found, _next), do: found

  defp reach([id | ids], found, next) do
    if id in found,
      do: reach(ids, found, next),
      else: reach(Map.get(next, id, []) ++ ids, MapSet.put(found, id), next)
  end

  defp group(lines), do: Enum.group_by(lines, &elem(&1, 0), &elem(&1, 1))

  # One part of the graph as `[{box, x, y}]` with its top at 0. `named` gives the column of a box;
  # without it the lines do.
  defp columns(boxes, lines, column_gap, named \\ nil) do
    ids = MapSet.new(boxes, & &1.id)
    lines = for {source, target} <- lines, source in ids, do: {source, target}
    {order, lines} = without_cycles(boxes, lines)
    {next, previous} = {group(lines), group(for {s, t} <- lines, do: {t, s})}
    ranks = if !named, do: ranks(order, next, previous)

    columns =
      boxes |> Enum.group_by(named || (&ranks[&1.id])) |> Enum.sort() |> Enum.map(&elem(&1, 1))

    start =
      for column <- columns, {box, y} <- stack(column, fn _ -> 0 end), into: %{}, do: {box.id, y}

    middles =
      Enum.reduce(@sweeps, start, fn
        :left, middles ->
          Enum.reduce(columns, middles, &settle(&1, &2, previous))

        :right, middles ->
          columns |> Enum.reverse() |> Enum.reduce(middles, &settle(&1, &2, next))
      end)

    top = boxes |> Enum.map(&(middles[&1.id] - &1.h / 2)) |> Enum.min()

    {placed, _x} =
      Enum.flat_map_reduce(columns, 0, fn column, x ->
        width = column |> Enum.map(& &1.w) |> Enum.max()

        {for(box <- column, do: {box, x, round(middles[box.id] - box.h / 2 - top)}),
         x + width + column_gap}
      end)

    placed
  end

  # Moves the boxes of one column to the middle of their neighbours on one side.
  defp settle(column, middles, neighbours) do
    wanted = fn box ->
      case neighbours[box.id] do
        nil -> middles[box.id]
        ids -> (ids |> Enum.map(&middles[&1]) |> Enum.sum()) / length(ids)
      end
    end

    for {box, middle} <- stack(column, wanted), into: middles, do: {box.id, middle}
  end

  # `[{box, middle}]`, near the wanted middles and without overlap.
  defp stack(column, wanted) do
    {stacked, _bottom} =
      column
      |> Enum.sort_by(wanted)
      |> Enum.map_reduce(nil, fn box, bottom ->
        middle = wanted.(box)
        middle = if bottom, do: max(middle, bottom + @row_gap + box.h / 2), else: middle
        {{box, middle}, middle + box.h / 2}
      end)

    push = Enum.sum(for {box, middle} <- stacked, do: middle - wanted.(box)) / length(stacked)
    for {box, middle} <- stacked, do: {box, middle - push}
  end

  # The column of each box: one after the last box that leads to it. A box nothing leads to
  # stands next to the first box it leads to.
  defp ranks(order, next, previous) do
    ranks =
      Enum.reduce(order, %{}, fn id, ranks ->
        Map.put(ranks, id, 1 + highest(for(before <- previous[id] || [], do: ranks[before])))
      end)

    Map.new(ranks, fn {id, rank} ->
      if previous[id], do: {id, rank}, else: {id, Enum.min(Enum.map(next[id], &ranks[&1])) - 1}
    end)
  end

  defp highest([]), do: -1
  defp highest(ranks), do: Enum.max(ranks)

  # Walks the graph depth first and leaves out the lines that lead back to where the walk came
  # from. Returns the ids so that every line points forward, and the lines that are left.
  defp without_cycles(boxes, lines) do
    next = group(lines)
    entered = MapSet.new(lines, &elem(&1, 1))
    starts = boxes |> Enum.map(& &1.id) |> Enum.sort_by(&(&1 in entered))

    {_seen, order, back} = Enum.reduce(starts, {%{}, [], MapSet.new()}, &walk(&1, &2, next))
    {order, Enum.reject(lines, &(&1 in back))}
  end

  defp walk(id, {seen, order, back}, next) when not is_map_key(seen, id) do
    {seen, order, back} =
      Enum.reduce(next[id] || [], {Map.put(seen, id, :open), order, back}, fn target, state ->
        {seen, order, back} = state

        if seen[target] == :open,
          do: {seen, order, MapSet.put(back, {id, target})},
          else: walk(target, state, next)
      end)

    {Map.put(seen, id, :done), [id | order], back}
  end

  defp walk(_id, state, _next), do: state

  defp grid([], _column_gap), do: []

  defp grid(boxes, column_gap) do
    across = boxes |> length() |> :math.sqrt() |> ceil() |> max(3)
    width = boxes |> Enum.map(& &1.w) |> Enum.max()
    height = boxes |> Enum.map(& &1.h) |> Enum.max()

    [
      for {box, i} <- Enum.with_index(boxes) do
        {box, rem(i, across) * (width + div(column_gap, 3)), div(i, across) * (height + @row_gap)}
      end
    ]
  end

  @doc """
  The line from the right side of one box to the left side of another, as `{path, x, y}` with
  the place of a label of that many letters. `curve` in `assets/js/hooks/flow_canvas.js` is the
  same sum.
  """
  def curve(from, to, letters \\ 0, direction \\ "right")

  # From the bottom of one box to the top of another. A label is as high as six letters are wide.
  def curve(from, to, letters, "down") do
    {path, x, y} = curve(turn(from), turn(to), min(letters, 1) * 6)
    {String.replace(path, ~r/(-?\d+) (-?\d+)/, "\\2 \\1"), y, x}
  end

  def curve(from, to, letters, _right) do
    {x1, y1} = {round(from.x + from.w), round(from.y + from.h / 2)}
    {x2, y2} = {round(to.x) - 3, round(to.y + to.h / 2)}
    bottom = round(max(from.y + from.h, to.y + to.h))

    cond do
      x2 >= x1 ->
        bend = max(round((x2 - x1) / 2), 32)
        {x, y} = label_at(x1, y1, x2, y2, letters)
        {"M#{x1} #{y1}C#{x1 + bend} #{y1} #{x2 - bend} #{y2} #{x2} #{y2}", x, y}

      # To the box itself: out at the side and in from below.
      from.x == to.x and from.y == to.y ->
        {"M#{x1} #{y1}C#{x1 + 56} #{y1} #{x1 - 48} #{bottom + 56} #{x1 - 48} #{bottom + 3}",
         x1 - 28, bottom + 20}

      # The target is behind the source: turn around, between the boxes or below both. A longer
      # line runs a little lower, so that two of them stay apart.
      true ->
        top = max(from.y, to.y)
        between = top - min(from.y + from.h, to.y + to.h)

        y =
          if between >= 24,
            do: round(top - between / 2),
            else: bottom + 12 + round(min((x1 - x2) / 25, 26))

        {"M#{x1} #{y1}C#{x1 + 32} #{y1} #{x1 + 32} #{y} #{x1} #{y}L#{x2} #{y}" <>
           "C#{x2 - 32} #{y} #{x2 - 32} #{y2} #{x2} #{y2}", round((x1 + x2) / 2), y}
    end
  end

  # In the middle, but on a line past other columns in the first gap, where no box covers it.
  defp label_at(x1, y1, x2, y2, letters) do
    part = min((letters * 3.5 + 28) / max(x2 - x1, 1), 0.5)
    part = if letters == 0, do: 0.5, else: part
    t = part * (1 + part) / 1.5

    {round(x1 + (x2 - x1) * (1.5 * t * (1 - t) + t * t * t)),
     round(y1 + (y2 - y1) * (3 * t * t - 2 * t * t * t))}
  end
end
