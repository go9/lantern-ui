# Facts for G1 to G4, and Q9: MIX_ENV=test mix run rubric/facts.exs <file stem>
# Q9 loads each broken version of the component into this VM and runs the tests again, so your
# files are never edited. A hook is broken in a copy of the repo, bundled and run through npm test.
defmodule Rubric.Facts do
  import ExUnit.CaptureIO, only: [with_io: 1]

  @hooks ["assets/js/lantern_ui_hooks.js" | Path.wildcard("assets/agent/*.js")]
  @unsafe ~r/\braw\(|\{:safe|innerHTML|insertAdjacentHTML|outerHTML/
  @first_attrs ~w(value checked open selected active disabled)a

  def run(stem) do
    path =
      Enum.find(
        Enum.map(~w(components/ agent/) ++ [""], &"lib/lantern_ui/#{&1}#{stem}.ex"),
        &File.exists?/1
      ) ||
        raise "no component file named #{stem}"

    source = File.read!(path)

    hooks =
      ~r/phx-hook=(?:\{[^}\n]*)?"(\w+)"/
      |> Regex.scan(source)
      |> Enum.map(&List.last/1)
      |> Enum.uniq()

    module =
      LanternUI.__all__()
      |> Map.values()
      |> Enum.find(&String.ends_with?(to_string(&1.module_info(:compile)[:source]), path))

    gates(stem, path, source, hooks, module)

    # First, since a test may change the working directory of this VM for a moment.
    broken = Enum.map(hooks, &{&1, copy_broken(&1, stem)})

    hook_tasks =
      Task.async(fn ->
        broken
        |> Task.async_stream(fn {hook, copy} -> {hook, test_hook(copy)} end,
          max_concurrency: 2,
          timeout: :infinity
        )
        |> Enum.map(fn {:ok, result} -> result end)
      end)

    survived = break_attr(path, source, module)
    hook_results = Task.await(hook_tasks, :infinity)
    for {hook, result} <- hook_results, do: IO.puts("   hook #{hook} -> #{result}")

    survived = survived + Enum.count(hook_results, fn {_, result} -> result =~ "SURVIVED" end)
    IO.puts("Q9 mutants survived: #{survived} -> #{if survived == 0, do: "yes", else: "no"}")
  end

  # G1 to G4

  defp gates(stem, path, source, hooks, module) do
    ids = length(Regex.scan(~r/unique_integer|put_id\(/, source))
    IO.puts("G1 applies if any: hooks #{list(hooks)}; generated ids #{ids}")

    for hook <- hooks do
      IO.puts("   tests naming #{hook}: #{list(js_tests(~r/\b#{hook}\b|\/#{stem}\.js/))}")
    end

    own_js =
      for hook <- hooks, range = hook_lines(hook) do
        case hook_source(hook) do
          {file, _} when file in @hooks -> {file, elem(range, 0), elem(range, 1)}
          {zag_file, _} -> {zag_file, 0, 1_000_000}
        end
      end

    unsafe = Enum.flat_map([{path, 0, 1_000_000} | own_js], &grep(&1, @unsafe))
    IO.puts("G2 unescaped-output patterns in the file and its own hook: #{list(unsafe)}")

    native = grep({path, 0, 1_000_000}, ~r/<(button|a|input|select|textarea|summary)\b|<\.link\b/)
    IO.puts("G3 native interactive elements: #{list(native)}; scripted: #{hooks != []}")

    aria =
      grep(
        {path, 0, 1_000_000},
        ~r/\brole=|aria-(controls|labelledby|describedby|activedescendant|owns)/
      )

    public = for {name, %{kind: :def}} <- module.__components__(), do: name
    conformance = File.read!("test/lantern_ui/aria_conformance_test.exs")
    covered = Enum.filter(public, &(conformance =~ ~r/\b#{&1}\b/))
    IO.puts("G4 applies if any: role or id reference at #{list(aria)}")
    IO.puts("   aria_conformance_test.exs names #{list(covered)} of #{list(public)}")
  end

  defp list([]), do: "none"
  defp list(items), do: Enum.join(items, " ")

  defp grep({file, from, to}, pattern) do
    for {line, i} <- file |> lines() |> Enum.with_index(),
        i in from..to,
        line =~ pattern,
        do: "#{file}:#{i + 1}"
  end

  defp lines(file), do: file |> File.read!() |> String.split("\n")

  defp js_tests(pattern),
    do: "test/js/*.mjs" |> Path.wildcard() |> Enum.filter(&(File.read!(&1) =~ pattern))

  defp hook_file(hook),
    do: Enum.find(@hooks, hd(@hooks), &(File.read!(&1) =~ ~r/^(export )?const #{hook} = /m))

  # First and last line of `const <hook> = {` in its file, counted from 0.
  defp hook_lines(hook) do
    lines = lines(hook_file(hook))

    if from = Enum.find_index(lines, &(&1 =~ ~r/^(export )?const #{hook} = /)) do
      rest =
        lines
        |> Enum.drop(from + 1)
        |> Enum.find_index(&(&1 =~ ~r/^(export )?(const|function|class) /))

      {from, if(rest, do: from + rest, else: length(lines))}
    end
  end

  # Q9: the attr, one read at a time

  defp break_attr(path, source, module) do
    attrs = for {_, %{attrs: attrs}} <- module.__components__(), a <- attrs, do: a
    in_order = Enum.sort_by(attrs, & &1.line)

    attr =
      Enum.find_value(@first_attrs, fn name -> Enum.find(in_order, &(&1.name == name)) end) ||
        Enum.find(in_order, &(&1.name not in [:class, :id, :rest] and &1.type != :global))

    default = inspect(Keyword.get(attr.opts, :default, if(attr.type == :boolean, do: false)))
    read = ~r/(@|assigns\.)#{attr.name}\b/
    lines = String.split(source, "\n")
    targets = for {line, i} <- code_lines(lines), line =~ read, do: i

    IO.puts(
      "Q9 attr `#{attr.name}` (default #{default}), #{length(targets)} reads; one mutant per line"
    )

    {all, near} = load_tests(module)
    if failed(all) > 0, do: raise("mix test fails without any mutant")

    results =
      for i <- targets do
        broken = List.update_at(lines, i, &Regex.replace(read, &1, fn _ -> default end))
        result = try_mutant(Enum.join(broken, "\n"), path, near, all)
        IO.puts("   #{path}:#{i + 1} -> #{result}")
        result
      end

    Enum.count(results, &(&1 == "SURVIVED"))
  end

  # Lines outside docs and attr declarations, with their index.
  defp code_lines(lines) do
    {kept, _} =
      lines
      |> Enum.with_index()
      |> Enum.flat_map_reduce(false, fn {line, i}, in_doc? ->
        cond do
          in_doc? -> {[], not String.contains?(line, ~s("""))}
          line =~ ~r/^\s*@(module)?doc\s+(~S)?"""/ -> {[], true}
          line =~ ~r/^\s*attr\(?\s*:/ -> {[], false}
          true -> {[{line, i}], false}
        end
      end)

    kept
  end

  # All test modules, and those whose file names one of the components: they fail first.
  defp load_tests(module) do
    :logger.remove_handler(:default)
    ExUnit.start(autorun: false, formatters: [], max_failures: 1)
    Code.require_file("test/test_helper.exs")
    names = module.__components__() |> Map.keys() |> Enum.join("|")
    files = Path.wildcard("test/**/*_test.exs")

    {:ok, loaded, _} =
      Kernel.ParallelCompiler.require(files, return_diagnostics: true)

    all = Enum.filter(loaded, &function_exported?(&1, :__ex_unit__, 0))
    # empties the queue that loading filled
    failed([])

    near =
      Enum.filter(all, fn test ->
        File.read!(to_string(test.__info__(:compile)[:source])) =~ ~r/\.(#{names})\b/
      end)

    {all, near}
  end

  defp try_mutant(source, path, near, all) do
    {compiled?, _} =
      Code.with_diagnostics(fn ->
        try do
          Code.compile_string(source, path)
          true
        rescue
          _ -> false
        end
      end)

    cond do
      not compiled? -> "INVALID (does not compile)"
      failed(near) > 0 or failed(all) > 0 -> "killed"
      true -> "SURVIVED"
    end
  end

  # Tests print; only the result matters here.
  defp failed(modules) do
    {%{failures: failures}, _printed} = with_io(fn -> ExUnit.run(modules) end)
    failures
  end

  # Q9: the hook. A line at the end of its file takes `updated` away, or `mounted` without one.

  defp copy_broken(hook, stem) do
    if source = hook_source(hook) do
      {file, object} = source
      copy = Path.join(System.tmp_dir!(), "rubric-#{hook}-#{System.pid()}")
      File.mkdir_p!(copy)

      for entry <- File.ls!("."),
          entry not in ~w(_build deps node_modules .git doc eval screenshots),
          do: File.cp_r!(entry, Path.join(copy, entry))

      File.ln_s!(Path.expand("node_modules"), Path.join(copy, "node_modules"))

      File.write!(
        Path.join(copy, file),
        "\n#{object}[#{object}.updated ? 'updated' : 'mounted'] = () => {}\n",
        [:append]
      )

      near = js_tests(~r/\b#{hook}\b|\/#{stem}\.js/)
      %{copy: copy, near: near, all: js_tests(~r//), what: "#{object} in #{file}"}
    end
  end

  defp test_hook(nil), do: "not defined in #{list(@hooks)}: break it by hand"

  defp test_hook(%{copy: copy, near: near, all: all, what: what}) do
    {_, 0} = System.cmd("npm", ["run", "build"], cd: copy, stderr_to_stdout: true)
    killed? = (near != [] and js_fails?(copy, near)) or js_fails?(copy, all)
    "#{if killed?, do: "killed", else: "SURVIVED"} (#{what})"
  after
    File.rm_rf!(copy)
  end

  defp js_fails?(copy, files) do
    {_, status} = System.cmd("node", ["--test" | files], cd: copy, stderr_to_stdout: true)
    status != 0
  end

  # `{file, object}`; a hook that loads its part on demand is broken there.
  defp hook_source(hook) do
    if range = hook_lines(hook) do
      part = ~r/import\("\.\/([\w\/]+\.js)"\)\.then\(\(m\) => m\.(\w+)\)/

      case Regex.run(part, Enum.at(lines(hook_file(hook)), elem(range, 0))) do
        [_, file, object] -> {"assets/js/" <> file, object}
        nil -> {hook_file(hook), hook}
      end
    end
  end
end

Rubric.Facts.run(hd(System.argv()))
