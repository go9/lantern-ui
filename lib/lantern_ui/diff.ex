defmodule LanternUI.Diff do
  @moduledoc false
  # The differences between two texts, for `diff_viewer/1`.

  # `List.myers_difference/2` takes time with the square of what changed. Up to this many lines
  # it needs some milliseconds. More lines are first cut at lines that both texts have once.
  @small 400

  # Two lines with more bytes or words together get no marked words.
  @max_bytes 4000
  @max_words 200

  @doc "A list of `{:same, lines}` and `{:changed, removed, added}`."
  def lines(old, new) do
    old
    |> diff(new)
    |> Enum.reject(&match?({_, []}, &1))
    |> Enum.chunk_by(&(elem(&1, 0) == :eq))
    |> Enum.map(fn
      [{:eq, _} | _] = same -> {:same, pick(same, :eq)}
      changed -> {:changed, pick(changed, :del), pick(changed, :ins)}
    end)
  end

  defp pick(ops, kind), do: for({^kind, lines} <- ops, line <- lines, do: line)

  defp diff(old, new) do
    {start, old, new} = common(old, new, [])
    {ending, old, new} = common(Enum.reverse(old), Enum.reverse(new), [])
    middle = middle(Enum.reverse(old), Enum.reverse(new))
    [{:eq, Enum.reverse(start)}] ++ middle ++ [{:eq, ending}]
  end

  defp common([line | old], [line | new], acc), do: common(old, new, [line | acc])
  defp common(old, new, acc), do: {acc, old, new}

  defp middle(old, new) when old == [] or new == [], do: [del: old, ins: new]

  defp middle(old, new) do
    if length(old) + length(new) <= @small,
      do: List.myers_difference(old, new),
      else: cut(old, new, anchors(old, new))
  end

  # shortcut: a long change without a line both texts have once counts as rewritten,
  # when people need more, cut it at rare lines too.
  defp cut(old, new, []), do: [del: old, ins: new]

  defp cut(old, new, anchors) do
    {parts, {old, new, _, _}} =
      Enum.flat_map_reduce(anchors, {old, new, 0, 0}, fn {i, j}, {old, new, from_i, from_j} ->
        {before_old, [line | old]} = Enum.split(old, i - from_i)
        {before_new, [_ | new]} = Enum.split(new, j - from_j)
        {diff(before_old, before_new) ++ [eq: [line]], {old, new, i + 1, j + 1}}
      end)

    parts ++ diff(old, new)
  end

  # Positions `{in_old, in_new}` of the lines both texts have once, in the same order in both.
  defp anchors(old, new) do
    in_new = once(new)
    in_both = for {line, i} <- once(old), j = in_new[line], do: {i, j}
    in_both |> Enum.sort() |> rising()
  end

  defp once(lines) do
    lines
    |> Enum.with_index()
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
    |> Enum.flat_map(fn
      {line, [i]} -> [{line, i}]
      _ -> []
    end)
    |> Map.new()
  end

  # The longest run of pairs whose second position only goes up (patience sorting).
  defp rising(pairs) do
    piles =
      Enum.reduce(pairs, %{}, fn {_, j} = pair, piles ->
        at = pile(piles, j, 0, map_size(piles))
        {_, run} = Map.get(piles, at - 1, {nil, []})
        Map.put(piles, at, {j, [pair | run]})
      end)

    {_, run} = Map.get(piles, map_size(piles) - 1, {nil, []})
    Enum.reverse(run)
  end

  defp pile(_piles, _j, at, at), do: at

  defp pile(piles, j, low, high) do
    middle = div(low + high, 2)

    if elem(piles[middle], 0) < j,
      do: pile(piles, j, middle + 1, high),
      else: pile(piles, j, low, middle)
  end

  @doc """
  Both lines as `[{:eq | :del | :ins, text}]`, or both as they are when they have too little in
  common for marked words to help.
  """
  def words(old, new) do
    with true <- byte_size(old) + byte_size(new) <= @max_bytes,
         {a, b} = {split(old), split(new)},
         true <- length(a) + length(b) <= @max_words,
         ops = List.myers_difference(a, b),
         ops = Enum.map(ops, fn {kind, words} -> {kind, Enum.join(words)} end),
         same = for({:eq, text} <- ops, do: String.length(String.trim(text))) |> Enum.sum(),
         true <- 4 * same >= String.length(old) + String.length(new) do
      {Enum.reject(ops, &match?({:ins, _}, &1)), Enum.reject(ops, &match?({:del, _}, &1))}
    else
      _ -> {old, new}
    end
  end

  defp split(line), do: Regex.scan(~r/\w+|\s+|[^\w\s]/u, line) |> List.flatten()
end
