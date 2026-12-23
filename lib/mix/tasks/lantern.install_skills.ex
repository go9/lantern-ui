defmodule Mix.Tasks.Lantern.InstallSkills do
  @shortdoc "Install the lantern-page skill and its rules for coding agents"

  @moduledoc """
  Give the coding agents of an app what they need to build pages with Lantern:

      mix lantern.install_skills
      mix lantern.install_skills --force

  It copies the `lantern-page` skill to `.claude/skills` and `.agents/skills`, and puts a short
  block of rules in `AGENTS.md`, between markers. The rest of `AGENTS.md` stays as it is.

  Run it again after an update of Lantern. It stops when a file of the skill is not what it would
  write, and `--force` replaces those. It fails when the skill names a file that does not exist,
  or when `AGENTS.md` or `CLAUDE.md` names a skill that is not there.
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, []} = OptionParser.parse!(args, strict: [force: :boolean])
    Mix.Task.run("loadpaths")
    source = Mix.Project.deps_paths()[:lantern_ui] || File.cwd!()

    case LanternUI.InstallSkills.run(source, File.cwd!(), opts) do
      {:ok, lines} ->
        Enum.each(lines, &Mix.shell().info(&1))

      {:error, problems} ->
        Mix.raise("mix lantern.install_skills:\n\n" <> Enum.map_join(problems, "\n", &"  #{&1}"))
    end
  end
end
