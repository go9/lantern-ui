defmodule LanternUI.Lint do
  @moduledoc """
  Scan `.ex` / `.exs` / `.heex` for arbitrary Tailwind pixel values, hardcoded
  palette colors, page-local greys, banned grouped-list markup, hand-rolled
  tables/buttons/form controls, repeated page shells within one route region
  (see `single_page_shell`), deprecated components, and unknown component/attr
  names with "did you mean" hints, and what `LanternUI.Lint.PageRules` finds in
  how a page is put together. Used by `mix lantern.lint`.
  """

  @extensions MapSet.new(~w(.ex .exs .heex))
  @skip_dirs MapSet.new(~w(deps _build node_modules .git cover doc .elixir_ls .elixir-tools))

  @arbitrary_text ~r/(?<![a-z-])(?:[a-z0-9-]+:)*text-\[(\d+(?:\.\d+)?)px\]/
  @arbitrary_box ~r/(?<![a-z-])(?:[a-z0-9-]+:)*(?:max-|min-)?(?:w|h|size)-\[(\d+(?:\.\d+)?)px\]/
  @hex_color ~r/(?<![a-z-])(?:[a-z0-9-]+:)*(?:text|bg|border|ring|fill|stroke|from|to|via|outline|decoration|caret|accent|shadow|divide)-\[#[0-9a-fA-F]{3,8}\]/
  @palette_color ~r/(?<![a-z-])(?:[a-z0-9-]+:)*(?:text|bg|border|ring|fill|stroke|from|to|via|outline|decoration|caret|accent|shadow|divide)-(?:slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose)-\d{2,3}\b/

  @group_band ~r/group_band|GroupBand|group-band/
  @raw_table ~r/<table[\s>]/
  @raw_button ~r/<button[\s>]/
  # Raw form controls. The opening tag is read by `open_tag/2`, which skips `>`
  # inside `{...}` and quotes, so `value={a |> b()}` does not end the tag early.
  @raw_input_open ~r/<(?:input|textarea|select)\b/
  @hidden_input ~r/\btype=(?:"hidden"|'hidden'|\{"hidden"\}|\{'hidden'\})/
  # `<.page_shell>`, `<Layout.page_shell>`, and fully qualified aliases.
  @page_shell_call ~r/<(?:[A-Z][\w.]*\.|\.)page_shell\b/
  @page_shell_close ~r/<\/(?:[A-Z][\w.]*\.|\.)page_shell\s*>/
  # Constructs that make the text between two shells a branch, so the shells are
  # alternatives and not duplicates. Each matches code, not prose: Elixir clause
  # heads and block openers on their own line, `else` on its own line, HEEx
  # control tags, and case arms (`:pattern ->` or `{...} ->` on a line of its own,
  # or `->` inside `<% ... %>`). An HTML comment's `-->` and a `fn x ->` inside an
  # attribute are not branches.
  # A function, not a module attribute: OTP 28 compiled regexes cannot be
  # escaped into module attributes on Elixir 1.18.
  defp branch_boundaries do
    [
      ~r/^\s*defp?\s/m,
      ~r/^\s*defmacrop?\s/m,
      ~r/^\s*(?:case|cond|if|unless)\b.*\bdo\s*$/m,
      ~r/^\s*else\s*$/m,
      ~r/<%=?\s*(?:case|cond|if|unless|else)\b/,
      ~r/<%[^%]*?->\s*%>/,
      ~r/^\s*(?::\w+|\{[^}<]*\}|\[[^\]<]*\]|_\w*|\d+|nil|true|false)(?:\s+when\s[^\n<]*)?\s*->\s*$/m
    ]
  end

  @lantern_table_call ~r/<\.(table|data_table|resource_list)\b/
  @component_call ~r/<\.([a-z][a-z0-9_]*[!?]?)\b/
  @local_def ~r/defp?\s+([a-z][a-z0-9_]*[!?]?)[\s(]/
  @def_line ~r/^\s*defp?\s+([a-z][a-z0-9_]*[!?]?)[\s(]/
  @attr_line ~r/^\s*(?:attr|slot)[\s(]/
  @component_module ~r/^\s*(?:use|import)\s+(?:Phoenix\.(?:Component|LiveComponent|LiveView)\b|[A-Z][\w.]*,\s*:(?:html|live_component|live_view|component|view)\b)/m
  @import_line ~r/^\s*import\s+([A-Z][\w.]*)/m
  # Opening tag up to the first unquoted `>`, `.`s flag for multiline tags.
  @open_tag ~r/<\.([a-z][a-z0-9_]*[!?]?)((?:[^>"']|"[^"]*"|'[^']*')*)>/
  @attr_token ~r/(?:^|\s)([a-zA-Z_:][a-zA-Z0-9_:.-]*)=/

  # Phoenix/LiveView core components: never lantern names, never flagged.
  @phoenix_core ~w(form link inputs_for live_title live_component dynamic_tag portal focus_wrap async_result)

  @doc """
  Walk `root` and return a list of finding maps.

  Options:

    * `:config` — path to a JSON allowlist file. Defaults to
      `root/.lantern-lint.json` when that file exists.
  """
  def scan(root, opts \\ []) do
    root = Path.expand(root)
    config = load_config(root, opts)
    inv = inventory()
    project = project_components(root)

    root
    |> list_files(config)
    |> Enum.flat_map(&scan_file(&1, root, config, inv, project))
    |> Enum.sort_by(&{&1.path, &1.line, &1.column})
  end

  @doc false
  def count_by_rule(findings) do
    Enum.reduce(findings, %{}, fn finding, acc ->
      Map.update(acc, finding.rule, 1, &(&1 + 1))
    end)
  end

  defp load_config(root, opts) do
    path =
      case Keyword.get(opts, :config) do
        nil -> Path.join(root, ".lantern-lint.json")
        given -> Path.expand(given)
      end

    raw =
      if File.exists?(path) do
        path |> File.read!() |> Jason.decode!()
      else
        %{}
      end

    %{
      exclude: List.wrap(raw["exclude"]),
      allow: List.wrap(raw["allow"]),
      allow_rules: allow_rules(raw["allow_rules"] || %{})
    }
  end

  # Rule-scoped allowlist: `%{"hand_button" => ["lib/vendor/**"]}` skips one
  # rule in vendored/component-internal files without blinding the other
  # rules there. Unknown rule names are ignored.
  @configurable_rules ~w(arbitrary_text_size arbitrary_box palette_color hex_color group_band hand_table hand_button hand_input single_page_shell deprecated_component unknown_component unknown_attr title_twice card_in_card solid_buttons form_without_id toggle_click)

  defp allow_rules(raw) when is_map(raw) do
    Map.new(@configurable_rules, fn rule ->
      # Phoenix generates `core_components.ex`, and its generators call it.
      own = if String.starts_with?(rule, "hand_"), do: ["**/core_components.ex"], else: []
      {String.to_atom(rule), own ++ List.wrap(raw[rule])}
    end)
  end

  defp allow_rules(_), do: allow_rules(%{})

  defp list_files(root, config), do: list_files(root, root, config)

  defp list_files(dir, root, config) do
    case File.ls(dir) do
      {:ok, names} ->
        Enum.flat_map(names, fn name ->
          path = Path.join(dir, name)
          rel = Path.relative_to(path, root)

          cond do
            name in @skip_dirs -> []
            excluded?(rel, config.exclude) -> []
            File.dir?(path) -> list_files(path, root, config)
            Path.extname(name) in @extensions -> [path]
            true -> []
          end
        end)

      {:error, _} ->
        []
    end
  end

  defp scan_file(path, root, config, inv, project) do
    rel = Path.relative_to(path, root)

    if allowed?(rel, config.allow) do
      []
    else
      source = File.read!(path)
      lines = String.split(source, "\n")
      local = local_defs(source)
      known = MapSet.union(project, imported_components(source))

      line_findings =
        lines
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {text, n} ->
          prev = if n > 1, do: Enum.at(lines, n - 2), else: ""

          if ignored_line?(text, prev) do
            []
          else
            findings_on_line(rel, n, text, inv, {local, known}, config)
          end
        end)

      line_findings ++ source_findings(rel, source, lines, inv, config)
    end
  end

  defp ignored_line?(text, prev) do
    String.contains?(text, "lantern-lint:ignore") or
      String.contains?(to_string(prev), "lantern-lint:ignore")
  end

  defp findings_on_line(rel, n, text, inv, names, config) do
    [
      {@arbitrary_text, :arbitrary_text_size},
      {@arbitrary_box, :arbitrary_box},
      {@palette_color, :palette_color},
      {@hex_color, :hex_color},
      {@group_band, :group_band}
    ]
    |> Enum.reject(fn {_regex, rule} -> rule_skipped?(config, rel, rule) end)
    |> Enum.flat_map(fn {regex, rule} -> collect(rel, n, text, regex, rule) end)
    |> Kernel.++(component_findings(rel, n, text, inv, names, config))
  end

  defp collect(rel, n, text, regex, rule) do
    regex
    |> Regex.scan(text, return: :index)
    |> Enum.map(fn [{start, len} | _] ->
      match = binary_part(text, start, len)

      %{
        path: rel,
        line: n,
        column: start + 1,
        rule: rule,
        match: match,
        hint: hint(rule, match)
      }
    end)
  end

  @doc false
  # `%{name => %{attrs: [String.t()], has_rest: boolean, deprecated: String.t() | nil}}`.
  # Unknown to the registry (custom app components, Phoenix core) is absent.
  def inventory do
    deprecated =
      Map.new(LanternUI.Deprecated.deprecated(), fn entry ->
        {Atom.to_string(entry.component), entry.replacement}
      end)

    for {_key, mod} <- LanternUI.__all__(),
        {name, spec} <- mod.__components__(),
        {fname, 1} <- mod.__info__(:functions),
        fname == name,
        into: %{} do
      sname = Atom.to_string(name)

      {
        sname,
        %{
          attrs: Enum.map(spec.attrs, &Atom.to_string(&1.name)),
          has_rest: Enum.any?(spec.attrs, &(&1.name == :rest)),
          deprecated: Map.get(deprecated, sname)
        }
      }
    end
  end

  defp confusables do
    Map.new(LanternUI.Deprecated.confusables(), fn entry ->
      {entry.guess, entry.suggestion}
    end)
  end

  # `<.name` call on one line: deprecated-use, confusable, or did-you-mean.
  # Names defined in the same file (`def`/`defp`, e.g. a module's own private
  # sub-components like `<.sep>`) are local, never guesses. Components the app
  # defines elsewhere (see `project_components/1`) or imports are not lantern's
  # to second-guess either: they only silence `unknown_component`, so a
  # deprecated lantern component is still reported.
  defp component_findings(rel, n, text, inv, {local, known}, config) do
    @component_call
    |> Regex.scan(text, return: :index)
    |> Enum.flat_map(fn [{start, len}, {ns, nl}] ->
      name = binary_part(text, ns, nl)
      match = binary_part(text, start, len)

      with false <- MapSet.member?(local, name),
           {rule, hint} <- check_component(name, inv),
           false <- rule == :unknown_component and MapSet.member?(known, name),
           false <- rule_skipped?(config, rel, rule) do
        [%{path: rel, line: n, column: start + 1, rule: rule, match: match, hint: hint}]
      else
        _ -> []
      end
    end)
  end

  defp local_defs(source) do
    @local_def
    |> Regex.scan(source, capture: :all_but_first)
    |> List.flatten()
    |> MapSet.new()
  end

  # Function components the app itself defines, from every `.ex` under `root`
  # (excludes ignored: an excluded vendor file still defines what the rest of the
  # app calls). A name counts when it is a `def`/`defp` that follows `attr`/`slot`
  # declarations, or any def in a module that uses/imports Phoenix.Component, a
  # LiveView, or an app's `use MyAppWeb, :html`.
  defp project_components(root) do
    root
    |> list_files(%{exclude: [], allow: []})
    |> Enum.filter(&(Path.extname(&1) == ".ex"))
    |> Enum.reduce(MapSet.new(), fn path, acc ->
      path |> File.read!() |> component_names() |> MapSet.union(acc)
    end)
  end

  defp component_names(source) do
    all? = Regex.match?(@component_module, source)

    {names, _pending} =
      source
      |> String.split("\n")
      |> Enum.reduce({MapSet.new(), false}, fn line, {names, pending} ->
        cond do
          match = Regex.run(@def_line, line, capture: :all_but_first) ->
            [name] = match
            {if(pending or all?, do: MapSet.put(names, name), else: names), false}

          Regex.match?(@attr_line, line) ->
            {names, true}

          true ->
            {names, pending}
        end
      end)

    names
  end

  # `import Mod` of a compiled module that exposes lantern-style components
  # (`__components__/0`, as every `use Phoenix.Component` module with attrs does).
  defp imported_components(source) do
    @import_line
    |> Regex.scan(source, capture: :all_but_first)
    |> Enum.flat_map(fn [mod] ->
      module = Module.concat([mod])

      if Code.ensure_loaded?(module) and function_exported?(module, :__components__, 0) do
        module.__components__() |> Map.keys() |> Enum.map(&Atom.to_string/1)
      else
        []
      end
    end)
    |> MapSet.new()
  end

  defp check_component(name, inv) do
    cond do
      Map.has_key?(inv, name) ->
        case inv[name].deprecated do
          nil -> nil
          replacement -> {:deprecated_component, "deprecated; use #{replacement} instead"}
        end

      name in @phoenix_core ->
        nil

      Map.has_key?(confusables(), name) ->
        {:unknown_component, "unknown component <.#{name}>; use #{confusables()[name]}"}

      suggestion = suggest(name, Map.keys(inv)) ->
        {:unknown_component, "unknown component <.#{name}>; did you mean <.#{suggestion}>?"}

      true ->
        nil
    end
  end

  # Whole-file rules: hand-rolled buttons/inputs/tables (raw elements can open
  # across lines, so these match on the source and map back to lines), a
  # second `<.page_shell>` in one file, and unknown attrs on components strict
  # enough to declare every attr (no `:rest`). Tables follow eval semantics: a
  # raw `<table>` is only a finding when the file uses no lantern table component.
  defp source_findings(rel, source, lines, inv, config) do
    source_collect(rel, source, lines, @raw_button, :hand_button, config) ++
      hand_input_findings(rel, source, lines, config) ++
      hand_table_findings(rel, source, lines, config) ++
      single_page_shell_findings(rel, source, lines, config) ++
      page_findings(rel, source, lines, config) ++
      unknown_attr_findings(rel, source, lines, inv, config)
  end

  defp page_findings(rel, source, lines, config) do
    for {rule, offset, match} <- LanternUI.Lint.PageRules.findings(source, rel),
        not rule_skipped?(config, rel, rule),
        finding <- finding_at(rel, source, lines, offset, match, rule) do
      finding
    end
  end

  # One page identity per route: a file that renders two `<.page_shell>` shows two
  # breadcrumb rows and two titles. Shells are grouped by the text between them:
  # a run with no branch construct between neighbours is one route region. A
  # region is a duplicate when it holds two unconditional shells, or an
  # unconditional shell next to a conditional one (`:if=`, which renders in some
  # cases). Two conditional shells alone are read as an if/else pair. The text
  # between shells skips each shell's own body.
  defp single_page_shell_findings(rel, source, lines, config) do
    if rule_skipped?(config, rel, :single_page_shell) do
      []
    else
      @page_shell_call
      |> Regex.scan(source, return: :index)
      |> Enum.map(fn [{start, _}] -> {start, conditional_tag?(source, start)} end)
      |> group_by_branch(source)
      |> Enum.filter(&duplicate_region?/1)
      |> List.flatten()
      |> Enum.flat_map(fn {offset, _} ->
        finding_at(rel, source, lines, offset, "page_shell", :single_page_shell)
      end)
    end
  end

  defp duplicate_region?(region) do
    conditional = Enum.count(region, fn {_, cond?} -> cond? end)
    unconditional = length(region) - conditional
    unconditional >= 2 or (unconditional >= 1 and conditional >= 1)
  end

  defp conditional_tag?(source, start), do: String.contains?(open_tag(source, start), ":if=")

  # Offset just past a shell: its self-closing tag, or its closing tag.
  defp shell_end(source, start) do
    tag_end = start + byte_size(open_tag(source, start))

    if String.ends_with?(open_tag(source, start), "/>") do
      tag_end
    else
      rest = binary_part(source, tag_end, byte_size(source) - tag_end)

      case Regex.run(@page_shell_close, rest, return: :index) do
        [{pos, len}] -> tag_end + pos + len
        nil -> tag_end
      end
    end
  end

  defp branch_between?(source, from, to) do
    between = binary_part(source, from, to - from)
    Enum.any?(branch_boundaries(), &Regex.match?(&1, between))
  end

  # Splits shells, in source order, into regions with no branch between neighbours.
  defp group_by_branch([], _source), do: []

  defp group_by_branch([{first, _} = head | rest], source) do
    {groups, current, _end} =
      Enum.reduce(rest, {[], [head], shell_end(source, first)}, fn {offset, _} = shell,
                                                                   {groups, [_ | _] = current,
                                                                    from} ->
        if branch_between?(source, from, offset) do
          {[Enum.reverse(current) | groups], [shell], shell_end(source, offset)}
        else
          {groups, [shell | current], shell_end(source, offset)}
        end
      end)

    Enum.reverse([Enum.reverse(current) | groups])
  end

  defp source_collect(rel, source, lines, regex, rule, config) do
    if rule_skipped?(config, rel, rule) do
      []
    else
      do_source_collect(rel, source, lines, regex, rule)
    end
  end

  defp rule_skipped?(config, rel, rule) do
    config |> rule_globs(rule) |> Enum.any?(&path_match?(rel, &1))
  end

  defp rule_globs(config, rule) do
    config |> Map.get(:allow_rules, %{}) |> Map.get(rule, [])
  end

  defp do_source_collect(rel, source, lines, regex, rule) do
    regex
    |> Regex.scan(source, return: :index)
    |> Enum.flat_map(fn [{start, len} | _] ->
      finding_at(rel, source, lines, start, binary_part(source, start, len), rule)
    end)
  end

  defp finding_at(rel, _source, lines, start, match, rule) do
    {line, column} = line_column(lines, start)
    prev = if line > 1, do: Enum.at(lines, line - 2), else: ""
    text = Enum.at(lines, line - 1, "")

    if ignored_line?(text, prev) do
      []
    else
      [
        %{
          path: rel,
          line: line,
          column: column,
          rule: rule,
          match: match,
          hint: hint(rule, match)
        }
      ]
    end
  end

  defp hand_input_findings(rel, source, lines, config) do
    if rule_skipped?(config, rel, :hand_input) do
      []
    else
      @raw_input_open
      |> Regex.scan(source, return: :index)
      |> Enum.flat_map(fn [{start, len}] ->
        tag = open_tag(source, start)

        if Regex.match?(@hidden_input, tag) do
          []
        else
          finding_at(rel, source, lines, start, binary_part(source, start, len), :hand_input)
        end
      end)
    end
  end

  @doc false
  # The opening tag starting at `start`, up to the first `>` outside braces and quotes.
  def open_tag(source, start) do
    rest = binary_part(source, start, byte_size(source) - start)
    binary_part(rest, 0, scan_close(rest, 0, 0, nil))
  end

  defp scan_close(bin, i, depth, quote) do
    if i >= byte_size(bin) do
      byte_size(bin)
    else
      c = :binary.at(bin, i)

      cond do
        quote != nil -> scan_close(bin, i + 1, depth, if(c == quote, do: nil, else: quote))
        c in [?", ?'] -> scan_close(bin, i + 1, depth, c)
        c == ?{ -> scan_close(bin, i + 1, depth + 1, nil)
        c == ?} -> scan_close(bin, i + 1, max(depth - 1, 0), nil)
        c == ?> and depth == 0 -> i + 1
        true -> scan_close(bin, i + 1, depth, nil)
      end
    end
  end

  defp hand_table_findings(rel, source, lines, config) do
    if rule_skipped?(config, rel, :hand_table) or Regex.match?(@lantern_table_call, source) do
      []
    else
      do_source_collect(rel, source, lines, @raw_table, :hand_table)
    end
  end

  defp unknown_attr_findings(rel, source, lines, inv, config) do
    if rule_skipped?(config, rel, :unknown_attr) do
      []
    else
      @open_tag
      |> Regex.scan(source, return: :index)
      |> Enum.flat_map(fn [{start, _}, {ns, nl}, {_as, al} = attrs_idx] ->
        name = binary_part(source, ns, nl)
        attrs = binary_part(source, elem(attrs_idx, 0), al)
        check_attrs(rel, source, lines, start, name, attrs, inv)
      end)
    end
  end

  defp check_attrs(rel, source, lines, tag_offset, name, attrs, inv) do
    with %{has_rest: false, attrs: known} <- Map.get(inv, name),
         [_ | _] = unknown <- attr_names(attrs) -- known do
      Enum.flat_map(unknown, fn attr ->
        offset = attr_offset(source, tag_offset, attrs, attr)
        {line, column} = line_column(lines, offset)

        hint =
          case suggest(attr, known) do
            nil -> "unknown attr #{attr} on <.#{name}>"
            suggestion -> "unknown attr #{attr} on <.#{name}>; did you mean #{suggestion}?"
          end

        [%{path: rel, line: line, column: column, rule: :unknown_attr, match: attr, hint: hint}]
      end)
    else
      _ -> []
    end
  end

  defp attr_names(attrs) do
    @attr_token
    |> Regex.scan(attrs, capture: :all_but_first)
    |> List.flatten()
    |> Enum.reject(&(String.starts_with?(&1, ":") or String.contains?(&1, "-")))
    |> Enum.uniq()
  end

  # Byte offset of `attr=` inside the tag's attr string, relative to the file.
  defp attr_offset(source, tag_offset, attrs, attr) do
    tag = binary_part(source, tag_offset, byte_size(source) - tag_offset)
    inner_offset = :binary.match(tag, attrs) |> elem(0)

    case :binary.match(attrs, attr <> "=") do
      {pos, _} -> tag_offset + inner_offset + pos
      :nomatch -> tag_offset
    end
  end

  defp line_column(lines, offset) do
    {line, line_start} =
      lines
      |> Enum.with_index(1)
      |> Enum.reduce_while({1, 0}, fn {text, n}, {_line, start} ->
        if offset < start + byte_size(text) + 1 do
          {:halt, {n, start}}
        else
          {:cont, {n + 1, start + byte_size(text) + 1}}
        end
      end)

    {line, offset - line_start + 1}
  end

  # A suggestion when the guess is a prefix of the candidate (or vice versa),
  # else on a close Jaro match with a small length difference — so `<.stat>`
  # finds `<.stat_card>` but a custom `<.my_modal>` stays silent.
  defp suggest(guess, candidates) do
    prefixed =
      Enum.filter(candidates, fn candidate ->
        String.starts_with?(candidate, guess) or String.starts_with?(guess, candidate)
      end)

    case Enum.sort_by(prefixed, &byte_size/1) do
      [best | _] when best != guess -> best
      _ -> closest(guess, candidates)
    end
  end

  defp closest(guess, candidates) do
    scored =
      candidates
      |> Enum.map(&{String.jaro_distance(guess, &1), abs(byte_size(guess) - byte_size(&1)), &1})
      |> Enum.filter(fn {score, diff, candidate} ->
        candidate != guess and score >= 0.85 and diff <= 2
      end)
      |> Enum.sort()

    case scored do
      [{_, _, best} | _] -> best
      [] -> nil
    end
  end

  defp hint(:arbitrary_text_size, match) do
    case Regex.run(~r/(\d+(?:\.\d+)?)px/, match) do
      [_, "11"] -> "use text-meta (11px) or text-mono-meta for ids"
      [_, "12"] -> "use text-caption (12px)"
      [_, "10"] -> "use text-micro (10px)"
      [_, "13"] -> "use text-footnote (13px)"
      [_, "15"] -> "use text-subhead (15px)"
      [_, "17"] -> "use text-headline (17px)"
      [_, "38"] -> "use text-display (38px)"
      _ -> "use a lantern text-* size (docs/scale.md)"
    end
  end

  defp hint(:arbitrary_box, _match) do
    "use a named size, rem, or a layout token — not an arbitrary pixel box"
  end

  defp hint(:palette_color, _match) do
    "use a semantic token (text-foreground-soft, text-danger, bg-success, …)"
  end

  defp hint(:hex_color, _match) do
    "use a grey role (foreground / soft / softest / muted-foreground), not a page-local hex"
  end

  defp hint(:group_band, _match) do
    "grouped lists are banned; use one flat list with a status column + filter chips (see docs/recipes.md)"
  end

  defp hint(:hand_table, _match) do
    "hand-rolled <table>; use table/1, data_table/1, or resource_list/1"
  end

  defp hint(:hand_button, _match) do
    ~s|hand-rolled <button>; use button/1 (size="icon" for icon-only) or a dialog action slot|
  end

  defp hint(:hand_input, _match) do
    "hand-rolled form control; use input/1, textarea/1, or select/1 (hidden inputs are exempt)"
  end

  defp hint(:single_page_shell, _match) do
    "one <.page_shell> per page; a second one adds a second breadcrumb row and title"
  end

  defp hint(:title_twice, _match) do
    "the title is already in page_shell; leave it out here"
  end

  defp hint(:card_in_card, _match) do
    "a card inside a card; use page_section for one of the two, or plain content"
  end

  defp hint(:solid_buttons, _match) do
    "each form and each dialog has one solid button, and so has the rest of the page; leave variant out on the others"
  end

  defp hint(:form_without_id, _match) do
    "give the form an id; without it LiveView loses what was typed when it reconnects"
  end

  defp hint(:toggle_click, _match) do
    "only shows or hides something; do it in the browser with JS.toggle/1 or open_dialog/1, or keep it in the address"
  end

  defp allowed?(rel, allows), do: Enum.any?(allows, &path_match?(rel, &1))
  defp excluded?(rel, excludes), do: Enum.any?(excludes, &path_match?(rel, &1))

  defp path_match?(rel, pattern) do
    rel == pattern or glob_match?(pattern, rel)
  end

  defp glob_match?(pattern, path) do
    regex =
      pattern
      |> Regex.escape()
      |> String.replace("\\*\\*", "\x00")
      |> String.replace("\\*", "[^/]*")
      |> String.replace("\x00", ".*")
      |> then(&Regex.compile!("^#{&1}$"))

    Regex.match?(regex, path)
  end
end
