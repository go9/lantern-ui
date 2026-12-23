defmodule Mix.Tasks.LanternUi.InstallSkills do
  @moduledoc false
  # The old name of `mix lantern.install_skills`. Remove it in 0.14.

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.shell().error(
      "warning: mix lantern_ui.install_skills is now mix lantern.install_skills; " <>
        "the old name goes away in 0.14"
    )

    Mix.Task.run("lantern.install_skills", args)
  end
end
