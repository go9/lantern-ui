defmodule LanternUI.RelativeTimeTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias LanternUI.Components.RelativeTime

  defp html(datetime, attrs \\ []) do
    render_component(&RelativeTime.relative_time/1, [datetime: datetime] ++ attrs)
  end

  defp text(datetime) do
    [{"time", _, [text | _]}] = datetime |> html() |> Floki.parse_fragment!()
    text
  end

  defp ago(seconds), do: DateTime.add(DateTime.utc_now(), -seconds)

  # test/js/relative_time_hook_test.mjs expects the same words from the browser.
  test "says how long ago or how soon" do
    for {seconds, words} <- [
          {59, "now"},
          {60, "1 min ago"},
          {3 * 60 + 40, "3 min ago"},
          {2 * 3600, "2 hr ago"},
          {86_400, "1 day ago"},
          {29 * 86_400, "29 days ago"},
          {90 * 86_400, "3 mo ago"},
          {800 * 86_400, "2 yr ago"},
          {-130, "in 2 min"},
          {-4 * 86_400 - 10, "in 4 days"}
        ],
        do: assert(text(ago(seconds)) == words)
  end

  test "a time element with the full date for hover and screen readers" do
    [time] = html(~U[2026-12-22 14:03:00Z], id: "t", class: "x") |> Floki.parse_fragment!()
    full = "December 22, 2026 at 2:03 PM UTC"

    assert Floki.attribute(time, "datetime") == ["2026-12-22T14:03:00Z"]
    assert Floki.attribute(time, "title") == [full]
    assert Floki.attribute(time, "class") == ["lui-relative-time x"]
    assert time |> Floki.find(".lui-sr-only") |> Floki.text() == ", " <> full
  end

  test "takes the naive times of Ecto as UTC, other zones as they are, and nothing for nil" do
    assert html(~N[2026-12-22 14:03:00]) =~ ~s(datetime="2026-12-22T14:03:00Z")

    paris = %DateTime{
      ~U[2026-12-22 15:03:00Z]
      | time_zone: "Europe/Paris",
        zone_abbr: "CET",
        utc_offset: 3600
    }

    assert html(paris) =~ ~s(datetime="2026-12-22T14:03:00Z")
    assert html(nil) == ""
    assert html(~U[2026-12-22 14:03:00Z], id: nil, class: nil) =~ ~s(id="lui-time-)
  end
end
