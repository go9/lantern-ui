defmodule LanternUI.PackageTest do
  use ExUnit.Case, async: true

  @project Mix.Project.config()

  test "asks for a LiveView that has the APIs the components use" do
    {:phoenix_live_view, requirement} = List.keyfind(@project[:deps], :phoenix_live_view, 0)
    refute Version.match?("1.0.18", requirement)
    assert Version.match?("1.1.0", requirement)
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
          "Tailwind Labs"
        ],
        do: assert(notices =~ holder)
  end
end
