defmodule LanternUI.StatusGlyphTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog
  import Phoenix.LiveViewTest, only: [render_component: 2]

  use LanternUI, only: [:status_glyph]

  defp status(status, assigns \\ []),
    do: render_component(&status_glyph/1, [status: status] ++ assigns)

  defp priority(priority, assigns \\ []),
    do: render_component(&priority_glyph/1, [priority: priority] ++ assigns)

  test "every status and every priority has a drawing of its own" do
    for {fun, values} <- [
          {&status/1, ~w(backlog todo in_progress working waiting done failed cancelled)},
          {&priority/1, ~w(urgent high medium low none)}
        ] do
      drawings = Enum.map(values, &(&1 |> fun.() |> Floki.parse_fragment!() |> Floki.raw_html()))
      assert length(Enum.uniq(drawings)) == length(values)
    end
  end

  test "a status is a circle: dashed, empty, half, part, with a dot, full or crossed" do
    for {status, filled, dashes, more, path} <- [
          {"backlog", "0", "1.6 2.2", [], []},
          {"todo", "0", "34.6 0", [], []},
          {"in_progress", "0", "34.6 0", [], ["M7 3.5a3.5 3.5 0 0 1 0 7z"]},
          {"working", "0", "9.6 25", ["5.5"], []},
          {"waiting", "0", "34.6 0", ["2"], []},
          {"done", "1", "34.6 0", [], ["M4.4 7.2l1.8 1.8 3.5-3.7"]},
          {"failed", "1", "34.6 0", [], ["M5 5l4 4M9 5l-4 4"]},
          {"cancelled", "0", "34.6 0", [], ["M5 5l4 4M9 5l-4 4"]}
        ] do
      svg = Floki.parse_fragment!(status(status))
      assert Floki.attribute(svg, "data-value") == [status]
      # The first circle is always the same one, so that a new status changes it on the page.
      assert [^filled] = Floki.attribute(svg, "circle", "fill-opacity")
      assert [^dashes] = Floki.attribute(svg, "circle", "stroke-dasharray")
      assert ["5.5" | ^more] = Floki.attribute(svg, "circle", "r")
      assert Floki.attribute(svg, "path", "d") == path
    end
  end

  test "an unknown value is drawn as the quiet one" do
    assert Floki.find(Floki.parse_fragment!(status("blocked")), "circle") ==
             Floki.find(Floki.parse_fragment!(status("todo")), "circle")

    assert priority("p9") =~ "M2 7h2.5"
    refute priority("p9") =~ "<rect"
  end

  test "is hidden from screen readers, or an image with a name" do
    for fun <- [&status/2, &priority/2] do
      assert fun.("done", []) =~ ~s(aria-hidden="true")
      refute fun.("done", []) =~ "role="

      labelled = fun.("done", label: "Finished")
      assert labelled =~ ~s(role="img")
      assert labelled =~ ~s(aria-label="Finished")
      refute labelled =~ "aria-hidden"
    end
  end

  test "an atom still works, with a warning" do
    :persistent_term.erase({LanternUI.Deprecated, {"status_glyph status", :cancelled}})
    log = capture_log(fn -> assert status(:cancelled) == status("cancelled") end)
    assert log =~ ~s(write status_glyph status="cancelled")
  end

  test "muted keeps the shape and drops the color" do
    assert status("done", muted: true) =~ "data-muted"
    refute status("done", []) =~ "data-muted"
  end

  test "claimed is open and dashed, and only for done and failed" do
    for status <- ~w(done failed) do
      assert status(status, []) =~ ~s(fill="currentColor")
      claimed = status(status, claimed: true)
      assert claimed =~ "data-claimed"
      assert claimed =~ "stroke-dasharray"
      refute claimed =~ "--lantern-surface"
    end

    refute status("todo", claimed: true) =~ "data-claimed"
  end

  test "skipped has a mark of its own" do
    refute status("skipped", []) == status("todo", [])
    assert status("skipped", []) =~ "<path"
  end
end
