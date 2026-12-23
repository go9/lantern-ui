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
          {&status/1, ~w(backlog todo in_progress done cancelled)},
          {&priority/1, ~w(urgent high medium low none)}
        ] do
      drawings = Enum.map(values, &(&1 |> fun.() |> Floki.parse_fragment!() |> Floki.raw_html()))
      assert length(Enum.uniq(drawings)) == 5
    end
  end

  test "a status is a circle: dashed, empty, half, full or crossed" do
    full = [{"r", "6.25"}, {"fill", "currentColor"}, {"stroke", "none"}]
    ring = [{"r", "5.5"}]

    for {status, circle, path} <- [
          {"backlog", ring ++ [{"stroke-dasharray", "1.6 2.2"}], []},
          {"todo", ring, []},
          {"in_progress", ring, ["M7 3.5a3.5 3.5 0 0 1 0 7z"]},
          {"done", full, ["M4.4 7.2l1.8 1.8 3.5-3.7"]},
          {"cancelled", ring, ["M5 5l4 4M9 5l-4 4"]}
        ] do
      svg = Floki.parse_fragment!(status(status))
      assert Floki.attribute(svg, "data-value") == [status]
      [{"circle", attributes, _}] = Floki.find(svg, "circle")
      assert Enum.sort(attributes) == Enum.sort([{"cx", "7"}, {"cy", "7"}] ++ circle)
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
end
