defmodule LanternUI.IconTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog
  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp render_icon(name) do
    assigns = %{name: name}

    ~H"""
    <LanternUI.Components.Icon.icon name={@name} />
    """
    |> rendered_to_string()
  end

  test "a known name renders its path data" do
    html = render_icon("chevron-down")

    assert html =~ "<path"
    assert html =~ "lui-icon"
  end

  test "an unknown name renders the svg with no path instead of raising" do
    html = capture_log(fn -> send(self(), {:html, render_icon("not-a-real-icon")}) end)
    assert is_binary(html)

    receive do
      {:html, html} ->
        # The svg survives — the layout keeps its box.
        assert html =~ "lui-icon"
        # Probe proving the refute below is not vacuous: a KNOWN name on the
        # same code path does emit a <path>, so its absence here is meaningful.
        assert render_icon("chevron-down") =~ "<path"
        refute html =~ "<path"
    end
  end

  test "an unknown name warns with the offending name" do
    log = capture_log(fn -> render_icon("not-a-real-icon") end)

    assert log =~ "unknown icon name"
    assert log =~ "not-a-real-icon"
  end

  test "a known name does not warn" do
    log = capture_log(fn -> render_icon("chevron-down") end)

    refute log =~ "unknown icon name"
  end

  test "only an icon that reads as itself when filled is marked fillable" do
    assert render_icon("bookmark") =~ "lui-icon-fillable"
    refute render_icon("photo") =~ "lui-icon-fillable"
  end

  test "every icon in an example exists" do
    names =
      for file <- Path.wildcard("lib/**/*.ex") ++ Path.wildcard("docs/*.md"),
          [name] <-
            Regex.scan(~r/icon(?: name)?(?:=|: )"([\w-]+)"/, File.read!(file),
              capture: :all_but_first
            ),
          not String.starts_with?(name, "hero-"),
          do: name

    assert Enum.uniq(names) -- LanternUI.Components.Icon.names() == []
  end

  test "is hidden from screen readers and sits on the text's line" do
    assert render_icon("photo") =~ ~s(aria-hidden="true")

    assert File.read!("assets/css/lantern_ui.css") =~
             ~r/\.lui-icon \{[^}]*vertical-align: -0\.125em;/
  end
end
