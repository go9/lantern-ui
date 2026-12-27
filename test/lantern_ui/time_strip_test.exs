defmodule LanternUI.TimeStripTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance

  @from ~U[2026-12-01 12:00:00Z]

  defp at(seconds), do: DateTime.add(@from, seconds)

  defp strip(more \\ []) do
    assigns = %{
      __changed__: nil,
      all:
        Keyword.merge(
          [
            from: @from,
            to: at(100),
            steps: [
              %{label: "Write", text: "25s", from: @from, to: at(25), color: "success"},
              %{label: "Checks", from: at(25), to: at(100), tip: "Checks, failed"}
            ],
            bars: [
              %{from: at(-5), to: at(10), color: "info", variant: "striped", tip: "ls"},
              %{from: at(90), to: at(200), patch: "/e/2"}
            ]
          ],
          more
        )
    }

    ~H"""
    <.time_strip id="s" label="The run" {@all}>
      <:trailing color="warning">Your review</:trailing>
      <:legend color="info" variant="striped">Checks</:legend>
    </.time_strip>
    """
    |> rendered_to_string()
    |> Floki.parse_document!()
  end

  defp all(doc, selector, name), do: Floki.attribute(doc, selector, name)

  test "steps and bars are percentages of the strip, and never reach beyond it" do
    doc = strip()

    assert all(doc, ".lui-time-strip-steps li", "style") ==
             ["left:0.0%;width:25.0%", "left:25.0%;width:75.0%"]

    assert all(doc, ".lui-time-strip-bars > *", "style") ==
             ["left:0.0%;width:10.0%", "left:90.0%;width:10.0%"]
  end

  test "a step says its words once, and a bar only to the eye" do
    doc = strip()
    assert all(doc, ".lui-time-strip-steps li", "title") == ["Write, 25s", "Checks, failed"]

    for {li, words} <-
          Enum.zip(Floki.find(doc, ".lui-time-strip-steps li"), ["Write, 25s", "Checks, failed"]),
        do: assert(li |> Floki.filter_out("[aria-hidden]") |> Floki.text(sep: "") =~ words)

    assert all(doc, ".lui-time-strip-bars[aria-hidden=true] a", "tabindex") == ["-1"]
    assert all(doc, ".lui-time-strip-bars a", "href") == ["/e/2"]
  end

  test "without on_range nothing can be pressed; with it a step chooses its time, and the chosen one the whole" do
    assert Floki.find(strip(), "button") == []

    doc = strip(on_range: "range", range: {@from, at(25)}, "phx-target": "#me")
    assert all(doc, "button", "aria-pressed") == ["true", "false"]
    assert all(doc, "button", "type") == ["button", "button"]

    assert [
             [["push", %{"event" => "range", "target" => "#me", "value" => none}]],
             [["push", %{"value" => second}]]
           ] = doc |> all("button", "phx-click") |> Enum.map(&Jason.decode!/1)

    assert none == %{"from" => nil, "to" => nil}
    assert second == %{"from" => "2026-12-01T12:00:25Z", "to" => "2026-12-01T12:01:40Z"}

    assert all(doc, ".lui-time-strip-range:not([data-part])", "style") == [
             "left:0.0%;width:25.0%"
           ]
  end

  test "it needs no hook without the axis and the choice" do
    assert all(strip(), "#s", "phx-hook") == ["LanternTimeStrip"]
    assert all(strip(axis: nil), "#s", "phx-hook") == ["LanternTimeStrip"]
    doc = strip(axis: false)
    assert all(doc, "#s", "phx-hook") == []
    assert Floki.find(doc, "[data-part=axis]") == []
  end

  test "nothing in it, and a time without length" do
    doc = strip(steps: nil, bars: nil, to: @from, range: {@from, @from})
    assert Floki.find(doc, ".lui-time-strip-steps li, .lui-time-strip-bars") == []
    assert all(doc, ".lui-time-strip-range", "style") == ["left:0.0%;width:0.0%"]
  end

  test "ARIA" do
    doc = strip(on_range: "range", range: {@from, at(25)})
    assert doc |> Floki.raw_html() |> ARIAConformance.audit() == []
  end
end
