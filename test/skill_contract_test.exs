defmodule LanternUI.SkillContractTest do
  use ExUnit.Case, async: true

  @skills ~w(lantern-page lantern-ui-components lantern-migration)
  @page "skills/lantern-page/SKILL.md"

  test "public skills have canonical frontmatter and no private portfolio paths" do
    assert "skills/*" |> Path.wildcard() |> Enum.map(&Path.basename/1) |> Enum.sort() ==
             Enum.sort(@skills)

    for name <- @skills do
      body = File.read!("skills/#{name}/SKILL.md")

      assert body =~ "name: #{name}"
      assert body =~ "license: MIT"
      assert body =~ "source: https://github.com/go9/lantern-ui"
      refute body =~ "~/Sites/"
      refute body =~ "/Users/"
      refute body =~ "orlando-umbrella"
      refute body =~ "enventory_new"
      refute body =~ "Flicker project"
    end
  end

  test "lantern-page stays short enough to be read" do
    assert length(String.split(File.read!(@page), "\n")) < 80
  end

  # Rules that do not agree are not followed.
  test "titles, lists and tabs have one answer, in the same words everywhere" do
    rules =
      for start <- ["- The title of a page is", "- A list is flat", "- Tabs switch between"] do
        @page
        |> File.read!()
        |> String.split("\n")
        |> Enum.find(&String.starts_with?(&1, start))
        |> String.trim_leading("- ")
      end

    for file <- ["priv/AGENTS.md", "docs/recipes.md"], rule <- rules do
      assert File.read!(file) =~ rule, "#{file} says it differently: #{rule}"
    end
  end

  test "what the guidance names exists" do
    components =
      for {_, module} <- LanternUI.__components__(),
          {name, _} <- module.__components__(),
          do: to_string(name)

    tasks = "lib/mix/tasks/*.ex" |> Path.wildcard() |> Enum.map(&Path.basename(&1, ".ex"))

    for file <- ["priv/AGENTS.md" | Path.wildcard("skills/lantern-page/**/*.md")] do
      text = File.read!(file)

      for [_, task] <- Regex.scan(~r/mix (lantern\.[a-z_.]+[a-z])/, text) do
        assert task in tasks, "#{file} names mix #{task}"
      end

      for [_, name] <- Regex.scan(~r/<\.([a-z_]+)/, text),
          name not in ~w(form link async_result) do
        assert name in components, "#{file} names <.#{name}>"
      end
    end

    recipes = File.read!("docs/recipes.md")

    for [_, name] <-
          Regex.scan(~r/recipe "([^"]+)"/, File.read!("skills/lantern-page/references/pages.md")) do
      assert recipes =~ "\n## #{name}\n", "docs/recipes.md has no recipe #{name}"
    end

    for file <- ["README.md", "AGENTS.md" | Path.wildcard("{docs,skills}/**/*.md")],
        file != "docs/UPGRADING.md" do
      refute File.read!(file) =~
               ~r/phoenix-page-design|lantern-recipes|page-recipes|lantern_ui\.install_skills/,
             "#{file} names something that is gone"
    end
  end
end
