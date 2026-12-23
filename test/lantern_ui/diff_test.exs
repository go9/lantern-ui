defmodule LanternUI.DiffTest do
  use ExUnit.Case, async: true

  alias LanternUI.Diff

  # The old and the new text again, from the changes.
  defp back(changes) do
    old =
      Enum.flat_map(changes, fn
        {:same, lines} -> lines
        {:changed, old, _} -> old
      end)

    new =
      Enum.flat_map(changes, fn
        {:same, lines} -> lines
        {:changed, _, new} -> new
      end)

    {old, new}
  end

  defp same(changes), do: for({:same, lines} <- changes, line <- lines, do: line)

  test "any two texts come back out of their changes" do
    :rand.seed(:exsss, {1, 2, 3})

    for size <- [0, 1, 5, 40, 600], kinds <- [2, 30, 5000], _ <- 1..3 do
      [old, new] = for _ <- 1..2, do: for(_ <- 1..size//1, do: "line #{:rand.uniform(kinds)}")
      changes = Diff.lines(old, new)
      assert back(changes) == {old, new}
      for {:changed, dels, adds} <- changes, do: assert(dels != [] or adds != [])
    end
  end

  test "a long text finds the few lines that changed, also when its lines repeat" do
    old = for i <- 1..3000, do: if(rem(i, 3) == 0, do: "end", else: "line #{i}")

    new =
      old |> List.replace_at(9, "first") |> List.delete_at(1500) |> List.insert_at(2900, "new")

    assert [
             {:same, _},
             {:changed, ["line 10"], ["first"]},
             {:same, _},
             {:changed, [_], []},
             {:same, _},
             {:changed, [], ["new"]},
             {:same, _}
           ] = Diff.lines(old, new)
  end

  test "a line that moved over many others is one removed and one added line" do
    old = for i <- 1..2000, do: "line #{i}"
    changes = Diff.lines(old, tl(old) ++ [hd(old)])
    assert length(same(changes)) == 1999
  end

  test "5,000 changed lines take well under a second" do
    old = for i <- 1..5000, do: "old value of setting #{i}"
    new = for i <- 1..5000, do: "new value of setting #{i}"
    {time, changes} = :timer.tc(fn -> Diff.lines(old, new) end)
    assert [{:changed, _, _}] = changes
    assert time < 1_000_000
  end

  test "only the words that changed are marked, unless almost all of them did" do
    assert Diff.words("retries: 3", "retries: 5") ==
             {[eq: "retries: ", del: "3"], [eq: "retries: ", ins: "5"]}

    assert Diff.words("the cat sat", "a dog ran off") == {"the cat sat", "a dog ran off"}
    long = String.duplicate("word ", 1000)
    assert Diff.words(long <> "a", long <> "b") == {long <> "a", long <> "b"}
  end
end
