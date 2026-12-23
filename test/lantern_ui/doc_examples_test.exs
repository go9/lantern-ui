defmodule LanternUI.DocExamplesTest do
  @moduledoc """
  Compiles every HEEx doc example of the public components in an app that did
  `use LanternUI`. Examples that fail today are listed in
  `test/known_failures/doc_examples.txt`, which may only get shorter.
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  defmodule Routes do
    @moduledoc false
    # The `~p` every Phoenix app has, without checking the route.
    defmacro sigil_p(path, _modifiers), do: path
  end

  @known "test/known_failures/doc_examples.txt"
         |> File.read!()
         |> String.split("\n", trim: true)
         |> Enum.reject(&String.starts_with?(&1, "#"))

  test "every doc example compiles, apart from the known failures" do
    examples = examples()
    assert length(examples) > 80

    results =
      examples
      |> Task.async_stream(fn {id, code} -> {id, compile(code)} end, timeout: :infinity)
      |> Enum.map(fn {:ok, result} -> result end)

    broken = for {id, error} <- results, error != nil, id not in @known, do: "#{id}\n#{error}"
    assert broken == [], "doc examples do not compile:\n\n" <> Enum.join(broken, "\n\n")

    fixed = @known -- for {id, error} <- results, error != nil, do: id
    assert fixed == [], "these compile now, or are gone; delete their lines: #{inspect(fixed)}"
  end

  test "an example with an unknown component or attribute fails" do
    assert compile("<.button>Save</.button>") == nil
    assert compile("<.buton>Save</.buton>") =~ "buton"
    assert compile("<.button nope=\"1\">Save</.button>") =~ "nope"
  end

  # `[{"button.button 2", code}]`: the second example in the docs of `button/1`.
  defp examples do
    for module <- LanternUI.__all__() |> Map.values() |> Enum.uniq(),
        {:docs_v1, _, _, _, moduledoc, _, docs} = Code.fetch_docs(module),
        components = Map.keys(module.__components__()),
        {name, %{"en" => text}} <-
          [{"moduledoc", moduledoc}] ++
            for({{:function, name, 1}, _, _, doc, _} <- docs, name in components, do: {name, doc}),
        {code, index} <- text |> code_blocks() |> Enum.with_index(1) do
      {"#{module |> Module.split() |> List.last() |> Macro.underscore()}.#{name} #{index}", code}
    end
  end

  # Fenced or indented blocks that hold a tag, before the attribute list LiveView adds.
  defp code_blocks(text) do
    [text | _] = String.split(text, "\n## Attributes\n")

    ~r/^```\w*\n((?s:.*?))^```|(?:\A|\n\n)((?: {4}.*(?:\n+(?= {4}))?)+)/m
    |> Regex.scan(text, capture: :all_but_first)
    |> Enum.map(&List.last/1)
    |> Enum.filter(&(&1 =~ ~r/<[.:A-Z]/))
  end

  # Returns the errors and warnings, or nil.
  defp compile(code) do
    template = {:sigil_H, [line: 1], [{:<<>>, [line: 1], [String.trim(code) <> "\n"]}, []]}

    module =
      quote do
        defmodule unquote(:"Elixir.LanternUI.DocExample#{System.unique_integer([:positive])}") do
          use Phoenix.Component
          use LanternUI
          use LanternUI.Agent
          import LanternUI.DocExamplesTest.Routes, warn: false
          alias Phoenix.LiveView.JS, warn: false
          def example(var!(assigns)), do: unquote(template)
        end
      end

    # with_io: LiveView prints its warnings as well.
    {{error, diagnostics}, _printed} =
      with_io(:stderr, fn ->
        Code.with_diagnostics(fn ->
          try do
            Code.compile_quoted(module, "example")
            nil
          rescue
            error -> Exception.message(error)
          end
        end)
      end)

    # A deprecated component may still show itself in its own docs.
    messages =
      for %{message: message} <- diagnostics, not (message =~ "is deprecated"), do: message

    if error || messages != [], do: Enum.join(List.wrap(error) ++ messages, "\n")
  end
end
