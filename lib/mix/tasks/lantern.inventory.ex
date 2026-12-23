defmodule Mix.Tasks.Lantern.Inventory do
  @shortdoc "List the components of this app and of Lantern"

  @moduledoc """
  Write `COMPONENTS.md`: the function components of your app with their attributes and slots,
  and those of Lantern, so that people and agents look at what exists before they build.

      mix lantern.inventory
      mix lantern.inventory --check        # fail when the file is out of date, for CI
      mix lantern.inventory button card    # print everything about these components
  """

  use Mix.Task

  @file_name "COMPONENTS.md"

  @impl Mix.Task
  def run(args) do
    {opts, names} = OptionParser.parse!(args, strict: [check: :boolean])
    Mix.Task.run("compile")
    app = Mix.Project.config()[:app]

    cond do
      names != [] -> print(LanternUI.Inventory.details(app, names))
      opts[:check] -> check(LanternUI.Inventory.render(app))
      true -> write(LanternUI.Inventory.render(app))
    end
  end

  defp write(text) do
    File.write!(@file_name, text)
    Mix.shell().info("lantern.inventory: wrote #{@file_name}")
  end

  defp check(text) do
    if File.read(@file_name) == {:ok, text},
      do: Mix.shell().info("lantern.inventory: #{@file_name} is up to date"),
      else: Mix.raise("#{@file_name} is out of date; run mix lantern.inventory and commit it")
  end

  defp print(results) do
    for {:ok, text} <- results, do: Mix.shell().info(text <> "\n")

    case for {:error, name} <- results, do: name do
      [] -> :ok
      unknown -> Mix.raise("no component named #{Enum.join(unknown, ", ")}; see #{@file_name}")
    end
  end
end
