defmodule LanternUI.Agent.CodeBlockTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector),
    do:
      html
      |> Floki.find(selector)
      |> Floki.text()
      |> String.trim()
      |> String.replace(~r/\s+/, " ")

  import LanternUI.Agent.CodeBlock

  defp block(assigns) do
    render(
      fn assigns ->
        ~H|<.code_block id="c" code={@code} old={@old} highlight={@highlight} />|
      end,
      Enum.into(assigns, %{old: nil, highlight: nil})
    )
  end

  # `{kind, number, text}` of each row, without the words for screen readers.
  defp rows(html) do
    for {_, attrs, _} = row <- Floki.find(html, "pre code") do
      spans = Floki.find(row, "code > span:not(.lui-sr-only)")
      attrs = Map.new(attrs)
      {attrs["data-kind"], attrs["data-n"], Floki.text(spans)}
    end
  end

  defp changed(html, kind),
    do:
      for(
        span <- Floki.find(html, ~s(code[data-kind="#{kind}"] [data-changed])),
        do: Floki.text(span)
      )

  test "numbers the lines, outside the text that is copied" do
    html = block(%{code: "a\r\n\n  <b>\n"})
    assert rows(html) == [{nil, "1", "a"}, {nil, "2", ""}, {nil, "3", "  <b>"}]
    assert Floki.attribute(html, "#c-copy", "data-from") == ["c-lines"]
    assert text(html, "figcaption > span") =~ "Code"
  end

  test "what is copied is the code, with every line break" do
    # Floki drops a text that is only white space.
    copied =
      %{code: "a\r\n\n  <b>\n", __changed__: nil}
      |> then(fn assigns -> ~H|<.code_block id="c" code={@code} />| end)
      |> rendered_to_string()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#c-lines")
      |> LazyHTML.text()

    assert copied == "a\n\n  <b>\n"
  end

  test "an empty code is one empty line" do
    assert rows(block(%{code: ""})) == [{nil, "1", ""}]
  end

  test "colors what the function calls keyword, string, number, function or comment" do
    lexer = fn code ->
      send(self(), {:lexed, code})

      [
        {:keyword_declaration, %{}, "def"},
        {:whitespace, %{}, " _"},
        {:name_function, %{}, ~c"run"},
        {:punctuation, %{}, "("},
        {:string, %{}, ["\"a\n", ?b, "\""]},
        {:number_integer, %{}, "1"},
        {:comment_single, %{}, "# x"}
      ]
    end

    html = block(%{code: "source", highlight: lexer})
    assert_received {:lexed, "source"}
    assert rows(html) == [{nil, "1", ~s|def _run("a|}, {nil, "2", ~s|b"1# x|}]

    colors =
      for {_, attrs, _} = span <- Floki.find(html, "[data-type]"),
          do: {Map.new(attrs)["data-type"], Floki.text(span)}

    assert colors == [
             {"keyword", "def"},
             {"function", "run"},
             {"value", "\"a"},
             {"value", "b\"1"},
             {"comment", "# x"}
           ]
  end

  test "a diff keeps every line, with its number before or after the change" do
    html = block(%{old: "a\nstore(14)\nz", code: "a\nstore(16)\nnew\nz"})

    assert rows(html) == [
             {nil, "1", "a"},
             {"del", "2", "store(14)"},
             {"add", "2", "store(16)"},
             {"add", "3", "new"},
             {nil, "4", "z"}
           ]

    assert changed(html, "del") == ["14"]
    assert changed(html, "add") == ["16"]
    assert text(html, "ins") == "+2 added"
    assert text(html, "del") == "−1 removed"

    assert ["Removed: ", "Added: ", "Added: "] =
             html |> Floki.find("pre .lui-sr-only") |> Enum.map(&Floki.text/1)

    assert Floki.find(html, "#c-copy") == []
  end

  test "a line that is quite another one is new as a whole" do
    html = block(%{old: "import a", code: "return nothing.at(all)"})
    assert rows(html) == [{"del", "1", "import a"}, {"add", "1", "return nothing.at(all)"}]
    assert changed(html, "del") ++ changed(html, "add") == []
  end

  test "a line whose colors changed is still the same line" do
    lexer = fn code -> [{if(code =~ "x", do: :string, else: :text), %{}, code}] end

    assert rows(block(%{old: "a", code: "a\nx", highlight: lexer})) == [
             {nil, "1", "a"},
             {"add", "2", "x"}
           ]
  end

  test "every optional attribute accepts nil, and the rest goes on the figure" do
    html =
      render(fn assigns ->
        ~H|<.code_block id={nil} code="a" old={nil} filename={nil} highlight={nil} class={nil} data-x="1" />|
      end)

    assert [_] = Floki.find(html, "figure[data-x]")
    html = render(fn assigns -> ~H|<.code_block code="a" filename="churn.ts" class="mine" />| end)
    assert text(html, "figure.mine figcaption > span:first-of-type") == "churn.ts"
  end
end
