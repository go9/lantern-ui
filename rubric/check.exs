# Q1, Q2, Q3, Q5 and Q12 for component files: mix run rubric/check.exs [file stem ...]
# An empty list means the item passes.
defmodule Rubric.Check do
  @sizes ~w(xs sm md lg xl)
  @colors ~w(neutral primary accent info success warning danger promo)
  @private ~r/flicker|goprint|enventory|skusync|foodfeed|livecode|suggestions uses/i
  @max_function_lines 150

  def run(only) do
    files =
      Path.wildcard("lib/lantern_ui/{components,agent}/*.ex") ++ ["lib/lantern_ui/charts.ex"]

    functions = Map.new(files, &{&1, functions(&1)})
    duplicates = duplicates(functions)

    for file <- Enum.sort(files), stem = Path.basename(file, ".ex"), only == [] or stem in only do
      source = File.read!(file)
      module = module(file)
      components = for {name, %{kind: :def} = spec} <- components(module), do: {name, spec}
      code = duplicates[file] || []

      IO.puts("#{stem} (#{length(components)} components)")
      print("Q1 api deviations", Enum.flat_map(components, &api/1), "; ")
      print("Q2 dead attrs", dead_attrs(components, source), " ")
      print("Q3 doc gaps", doc_gaps(components, module), " ")
      print("Q5 duplicated or over-long", code ++ long(functions[file]), "; ")
      print("Q12 private names at lines", private_lines(source), " ")
    end
  end

  defp print(title, found, joiner),
    do: IO.puts("  #{title} (#{length(found)}): #{Enum.join(found, joiner)}")

  defp module(file) do
    LanternUI.__all__()
    |> Map.values()
    |> Enum.find(&String.ends_with?(to_string(&1.module_info(:compile)[:source]), file))
  end

  defp components(nil), do: []
  defp components(module), do: module.__components__()

  # Q1

  defp api({name, %{attrs: attrs}}) do
    by = Map.new(attrs, &{&1.name, &1})
    links = Enum.filter([:navigate, :patch, :href], &by[&1])

    found = [
      for(
        %{type: :atom, opts: opts} = a <- attrs,
        opts[:values],
        do: "#{a.name}: enum typed :atom"
      ),
      if(not match?(%{type: :any}, by[:class]), do: "class missing or not :any"),
      if(not Enum.any?(attrs, &(&1.type == :global)), do: "no :global rest"),
      size(by[:size]),
      if(length(links) in 1..2, do: "link attrs #{inspect(links)} (need all three)"),
      for(l <- links, by[l].type != :string, do: "#{l} typed #{by[l].type}"),
      for(a <- attrs, to_string(a.name) =~ ~r/(^|_)event$/, do: "#{a.name}: event attr not on_*"),
      if(by[:tone], do: "tone (use color)"),
      if(by[:color] && (by.color.opts[:values] || [:none]) -- @colors != [],
        do: "color values #{inspect(by.color.opts[:values])}"
      )
    ]

    for text <- List.flatten(found), text, do: "#{name}: #{text}"
  end

  defp size(nil), do: nil
  defp size(%{type: type}) when type != :string, do: "size typed #{type}"

  defp size(%{opts: opts}) do
    values = Enum.reject(opts[:values] || [], &String.starts_with?(&1, "icon"))

    [
      if(values -- @sizes != [], do: "size values #{inspect(values)}"),
      if(opts[:default] != "md", do: "size default #{inspect(opts[:default])}")
    ]
  end

  # Q2: an attr that the code outside docs and declarations never reads

  defp dead_attrs(components, source) do
    code =
      ~r/@(module)?doc\s+(~S)?""".*?"""/s
      |> Regex.replace(source, "")
      |> String.replace(~r/^\s*attr[ (]\s*:.*$/m, "")

    for {name, %{attrs: attrs}} <- components,
        %{type: type} = attr when type != :global <- attrs,
        a = attr.name,
        not (code =~ ~r/@#{a}\b|assigns\.#{a}\b|assigns\[:#{a}\]|\b#{a}: |:#{a}\b/),
        do: "#{name}.#{a}:#{attr.line}"
  end

  # Q3

  defp doc_gaps(components, module) do
    docs =
      case module && Code.fetch_docs(module) do
        {:docs_v1, _, _, _, _, _, docs} ->
          for {{:function, name, 1}, _, _, %{"en" => text}, _} <- docs,
              into: %{},
              do: {name, text}

        _ ->
          %{}
      end

    Enum.concat([
      for(
        {name, _} <- components,
        not ((docs[name] || "") =~ ~r/<(\.|[A-Z][\w.]*\.)#{name}[\s\/>]/),
        do: "#{name}:no-own-HEEx-example"
      ),
      for(
        {name, spec} <- components,
        a <- spec.attrs,
        a.doc in [nil, ""],
        do: "#{name}.#{a.name}:#{a.line}"
      ),
      for(
        {name, spec} <- components,
        s <- spec.slots,
        s.doc in [nil, ""],
        do: "#{name}:#{s.name}"
      )
    ])
  end

  # Q5: `{name/arity, first line, last line, kind, size, hash of the body without names of variables}`

  defp functions(file) do
    ast = file |> File.read!() |> Code.string_to_quoted!(token_metadata: true)

    {_, found} =
      Macro.prewalk(ast, [], fn
        {kind, meta, [head, [do: body]]} = node, found when kind in [:def, :defp] ->
          {name, _, args} = with {:when, _, [head | _]} <- head, do: head
          body = anonymous(body)

          function = %{
            name: "#{name}/#{length(args || [])}:#{meta[:line]}",
            lines: (meta[:end] || meta)[:line] - meta[:line] + 1,
            helper?: kind == :defp and String.length(Macro.to_string(body)) >= 80,
            hash: :erlang.phash2(body)
          }

          {node, [function | found]}

        node, found ->
          {node, found}
      end)

    found
  end

  defp anonymous(ast) do
    Macro.prewalk(ast, fn
      {name, _, context} when is_atom(name) and is_atom(context) -> {:v, [], nil}
      {name, _, args} -> {name, [], args}
      other -> other
    end)
  end

  defp duplicates(functions) do
    for({file, list} <- functions, %{helper?: true} = f <- list, do: {file, f})
    |> Enum.group_by(fn {_, f} -> f.hash end)
    |> Enum.filter(fn {_, same} -> same |> Enum.uniq_by(&elem(&1, 0)) |> length() > 1 end)
    |> Enum.flat_map(fn {_, same} ->
      for {file, f} <- same, do: {file, "#{f.name} (x#{length(same)} files)"}
    end)
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
  end

  defp long(functions) do
    for %{lines: lines, name: name} <- functions,
        lines > @max_function_lines,
        do: "#{name} is #{lines} lines"
  end

  # Q12

  defp private_lines(source) do
    for {line, n} <- source |> String.split("\n") |> Enum.with_index(1), line =~ @private, do: n
  end
end

Rubric.Check.run(System.argv())
