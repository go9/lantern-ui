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
    log = capture_log(fn -> assert status(:cancelled) == status("cancelled") end)
    assert log =~ ~s(write status_glyph status="cancelled")
  end
end
