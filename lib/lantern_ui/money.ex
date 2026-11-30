defmodule LanternUI.Money do
  @moduledoc """
  Format and parse the amounts shown by `<.input type="money">`.

      LanternUI.Money.format(4_000_000)                      #=> "4,000,000"
      LanternUI.Money.format("1234.5", decimals: 2)          #=> "1,234.5"
      LanternUI.Money.parse("$4,000,000.00")                 #=> "4000000"
      LanternUI.Money.parse("1.234,50", separator: ".", decimal_mark: ",", decimals: 2)
      #=> "1234.50"

  `format/2` is what the server renders; the `LanternMoney` hook applies the
  same rules while the user types. `parse/2` turns a submitted string back into
  a plain number string (`"40000"`, `"1234.50"`) that Ecto casts to `:integer`
  or `:decimal`; it returns `nil` for an empty value.

  Options (the same as the input's attrs): `separator` (default `","`),
  `decimal_mark` (default `"."`), `decimals` (`0` or `2`, default `0`) and
  `max_digits` (whole-number digits kept, default unlimited). With `decimals: 0`
  anything after the decimal mark is dropped, so `"$4,000.00"` is `4000`.
  """

  @doc "Group a number (integer, float, Decimal or string) for display."
  @spec format(term(), keyword()) :: String.t()
  def format(value, opts \\ []) do
    opts = options(opts)

    case digits(value, opts) do
      nil -> ""
      {int, nil} -> group(int, opts.separator)
      {int, frac} -> group(int, opts.separator) <> opts.decimal_mark <> frac
    end
  end

  @doc "The plain number string for a formatted amount, or `nil` when empty."
  @spec parse(term(), keyword()) :: String.t() | nil
  def parse(value, opts \\ []) do
    opts = options(opts)

    case digits(value, opts) do
      nil -> nil
      {int, frac} when frac in [nil, ""] -> int
      {int, frac} -> int <> "." <> frac
    end
  end

  @doc false
  def options(opts) do
    opts = Map.new(opts)
    separator = Map.get(opts, :separator) || ","
    mark = Map.get(opts, :decimal_mark) || "."

    if separator == mark do
      raise ArgumentError,
            "money separator and decimal_mark must differ, both are #{inspect(mark)}"
    end

    %{
      separator: separator,
      decimal_mark: mark,
      decimals: Map.get(opts, :decimals) || 0,
      max_digits: Map.get(opts, :max_digits)
    }
  end

  # {whole_digits, fraction_or_nil}, or nil for an empty value. A fraction of
  # "" means the user typed the mark and nothing after it yet ("4,000.").
  defp digits(nil, _opts), do: nil

  defp digits(value, opts) when is_integer(value),
    do: digits(Integer.to_string(value), %{opts | decimal_mark: "."})

  defp digits(value, opts) when is_float(value) do
    value
    |> :erlang.float_to_binary(decimals: opts.decimals)
    |> digits(%{opts | decimal_mark: "."})
  end

  defp digits(%{__struct__: Decimal} = value, opts) do
    # Decimal is optional for consumers, so no compile-time reference to it.
    Decimal |> apply(:to_string, [value, :normal]) |> digits(%{opts | decimal_mark: "."})
  end

  defp digits(value, opts) when is_binary(value) do
    {int, frac} =
      case String.split(value, opts.decimal_mark, parts: 2) do
        [int] -> {only_digits(int), nil}
        [int, _frac] when opts.decimals == 0 -> {only_digits(int), nil}
        [int, frac] -> {only_digits(int), frac |> only_digits() |> String.slice(0, opts.decimals)}
      end

    int = int |> String.trim_leading("0") |> cap(opts.max_digits)

    cond do
      int == "" and frac == nil -> if String.contains?(value, "0"), do: {"0", nil}, else: nil
      int == "" -> {"0", frac}
      true -> {int, frac}
    end
  end

  defp digits(value, opts), do: value |> to_string() |> digits(opts)

  defp only_digits(text), do: for(<<c <- text>>, c in ?0..?9, into: "", do: <<c>>)

  defp cap(int, nil), do: int
  defp cap(int, max), do: String.slice(int, 0, max)

  defp group(int, separator) do
    int
    |> String.reverse()
    |> String.to_charlist()
    |> Enum.chunk_every(3)
    |> Enum.map_join(separator, &List.to_string/1)
    |> String.reverse()
  end
end
