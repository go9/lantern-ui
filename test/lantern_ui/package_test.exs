defmodule LanternUI.PackageTest do
  use ExUnit.Case, async: true

  @project Mix.Project.config()

  test "asks for a LiveView that has the APIs the components use" do
    {:phoenix_live_view, requirement} = List.keyfind(@project[:deps], :phoenix_live_view, 0)
    refute Version.match?("1.1.17", requirement)
    assert Version.match?("1.1.18", requirement)
  end

  test "ships its license and the notice of every library in the bundles" do
    files = @project[:package][:files]
    assert "LICENSE" in files
    assert "THIRD_PARTY_NOTICES.md" in files

    notices = File.read!("THIRD_PARTY_NOTICES.md")

    for holder <- [
          "Chakra UI",
          "Floating UI contributors",
          "Daishi Kato",
          "Netoum.com",
          "Tailwind Labs",
          "Shane Levine",
          "Florian Kiem"
        ],
        do: assert(notices =~ holder)
  end

  test "ships no test material, private name or comparison with another library" do
    files = shipped()
    assert "docs/recipes.md" in files
    assert Enum.filter(files, &(&1 =~ ~r"/qa-|docs/upstreams|\.png$")) == []

    named =
      for file <- files,
          text = file |> File.read!() |> String.replace("lantern-demo.flickercloud.com", ""),
          text =~ ~r/fluxon|flicker|goprint|enventory|skusync|foodfeed|\(#\d{3,}\)/i,
          do: file

    assert named == []
  end

  test "names one version everywhere" do
    version = @project[:version]
    wanted = "~> " <> (version |> String.split(".") |> Enum.take(2) |> Enum.join("."))

    asked =
      for file <- shipped() ++ Path.wildcard("rubric/*"),
          File.regular?(file),
          [_, found] <- Regex.scan(~r/\{:lantern_ui, "([^"]+)"/, File.read!(file)),
          do: {file, found}

    assert {"README.md", wanted} in asked
    assert Enum.reject(asked, fn {_file, found} -> found == wanted end) == []

    assert [_, ^version] = Regex.run(~r/^## \[([^\]]+)\]/m, File.read!("CHANGELOG.md"))
    assert File.read!("llms.txt") =~ "# LanternUI #{version} "
  end

  # What `mix hex.build` puts in the package.
  defp shipped do
    package = @project[:package]

    for pattern <- package[:files],
        path <- Path.wildcard(pattern, match_dot: true),
        file <-
          if(File.dir?(path), do: Path.wildcard(path <> "/**", match_dot: true), else: [path]),
        File.regular?(file),
        not Enum.any?(package[:exclude_patterns], &String.contains?(file, &1)),
        do: file
  end
end
