defmodule LanternUI.InstallSkills do
  @moduledoc false
  # `mix lantern.install_skills`: the `lantern-page` skill and the rules for `AGENTS.md`.

  @skill "lantern-page"
  # Claude Code reads the first, most other agents the second.
  @folders [".claude/skills", ".agents/skills"]
  @retired ~w(phoenix-page-design lantern-recipes)
  # What `mix phx.new` writes in `AGENTS.md` for an app without a component library.
  @contrary [
    "component for form inputs from `core_components.ex`",
    "your own tailwind-based components",
    "world-class UI designs",
    "visually stunning"
  ]
  @package "deps/lantern_ui"
  @start_marker "<!-- lantern-ui:rules:start -->"
  @end_marker "<!-- lantern-ui:rules:end -->"

  @doc """
  Install from the package in `source` into the app in `target`. Returns the lines to print, or
  `{:error, problems}`. A problem in the package, or a file that someone changed, stops it before
  it writes; `force: true` replaces changed files.
  """
  def run(source, target, opts \\ []) do
    files = skill_files(source, target)
    dead = dead_paths(source, files)
    changed = if opts[:force], do: [], else: changed(files, target)

    cond do
      dead != [] ->
        {:error, dead}

      changed != [] ->
        {:error,
         Enum.map(changed, &"#{&1} is not what this version installs") ++
           ["Run it with --force to replace them. Rules of your own go in AGENTS.md."]}

      true ->
        for {path, content} <- files, folder <- @folders do
          dest = Path.join([target, folder, @skill, path])
          File.mkdir_p!(Path.dirname(dest))
          File.write!(dest, content)
        end

        agents = install_agents(source, target)

        case dead_mentions(target) do
          [] ->
            {:ok,
             Enum.map(@folders, &"#{&1}/#{@skill}: installed") ++ [agents | contrary(target)]}

          problems ->
            {:error, problems}
        end
    end
  end

  # `[{"SKILL.md", content}, {"references/pages.md", content}, ...]`. A path dependency is not in
  # `deps`, so its real place goes in the copy.
  defp skill_files(source, target) do
    root = Path.join([source, "skills", @skill])

    package =
      if File.dir?(Path.join(target, @package)), do: @package, else: relative(source, target)

    for file <- Path.wildcard(Path.join(root, "**/*")), File.regular?(file) do
      content = File.read!(file)

      content =
        if Path.extname(file) == ".md",
          do: String.replace(content, @package, package),
          else: content

      {Path.relative_to(file, root), content}
    end
  end

  # `Path.relative_to/3` with `force: true`, which Elixir 1.15 does not have.
  defp relative(source, target) do
    [from, to] = for path <- [target, source], do: path |> Path.expand() |> Path.split()
    same = from |> Enum.zip(to) |> Enum.take_while(fn {a, b} -> a == b end) |> length()
    path = List.duplicate("..", length(from) - same) ++ Enum.drop(to, same)
    if path == [], do: ".", else: Path.join(path)
  end

  # What a file of the skill links to, or names in the package, has to be there.
  defp dead_paths(_source, []), do: ["the package has no skills/#{@skill}/SKILL.md"]

  defp dead_paths(source, files) do
    names = Enum.map(files, &elem(&1, 0))

    for {file, content} <- files,
        Path.extname(file) == ".md",
        path <- links(file, content) ++ package_paths(content),
        path not in names and not File.exists?(Path.join(source, path)),
        uniq: true,
        do: "skills/#{@skill}/#{file} names #{path}, which does not exist"
  end

  defp links(file, content) do
    for [_, link] <- Regex.scan(~r/\]\(([^)#]+)[^)]*\)/, content), not (link =~ "://") do
      file
      |> Path.dirname()
      |> Path.join(link)
      |> Path.relative_to(".")
      |> String.trim_leading("./")
    end
  end

  defp package_paths(content) do
    for [_, path] <- Regex.scan(~r{lantern_ui/((?:docs|priv|skills)/[\w./-]*\w)}, content),
        do: path
  end

  defp changed(files, target) do
    for folder <- @folders,
        {path, content} <- files,
        dest = Path.join([folder, @skill, path]),
        {:ok, old} <- [File.read(Path.join(target, dest))],
        old != content,
        do: dest
  end

  defp install_agents(source, target) do
    [_, rest] =
      source
      |> Path.join("priv/AGENTS.md")
      |> File.read!()
      |> String.split(@start_marker, parts: 2)

    [inner, _] = String.split(rest, @end_marker, parts: 2)
    block = @start_marker <> inner <> @end_marker
    dest = Path.join(target, "AGENTS.md")

    case File.read(dest) do
      {:error, _} ->
        File.write!(dest, block <> "\n")
        "AGENTS.md: created"

      {:ok, existing} ->
        with [before, rest] <- String.split(existing, @start_marker, parts: 2),
             [_old, after_block] <- String.split(rest, @end_marker, parts: 2) do
          File.write!(dest, before <> block <> after_block)
          "AGENTS.md: rules updated"
        else
          _ ->
            File.write!(dest, String.trim_trailing(existing) <> "\n\n" <> block <> "\n")
            "AGENTS.md: rules added"
        end
    end
  end

  defp contrary(target) do
    for {line, number} <- lines(target, "AGENTS.md"),
        Enum.any?(@contrary, &(line =~ &1)),
        do: "AGENTS.md:#{number} says the opposite, delete it: #{String.slice(line, 0, 70)}…"
  end

  defp lines(target, file) do
    case File.read(Path.join(target, file)) do
      {:ok, text} -> text |> String.split("\n") |> Enum.with_index(1)
      {:error, _} -> []
    end
  end

  # An instruction that names a skill which is not there is worse than none: agents stop looking.
  defp dead_mentions(target) do
    mentions =
      for file <- ["AGENTS.md", "CLAUDE.md"],
          {line, number} <- lines(target, file),
          problem <- dead_in_line(line, target),
          do: "#{file}:#{number} names #{problem}"

    folders =
      for folder <- ["skills" | @folders],
          name <- @retired,
          File.dir?(Path.join([target, folder, name])),
          do: "#{folder}/#{name} is replaced by #{@skill}; delete it"

    mentions ++ folders
  end

  defp dead_in_line(line, target) do
    paths =
      for [path] <- Regex.scan(~r{[\w./~-]*skills/[\w-]+/SKILL\.md}, line),
          not File.exists?(Path.expand(path, target)),
          do: "#{path}, which does not exist"

    retired = for name <- @retired, line =~ name, do: "#{name}, which #{@skill} replaces"
    paths ++ retired
  end
end
