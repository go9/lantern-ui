defmodule LanternUI.TooltipTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Tooltip
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp root(doc, name), do: Floki.attribute(doc, "#t", name)
  defp tip(doc), do: Floki.find(doc, "[role=tooltip]")

  test "wraps the control, with a hidden hint" do
    assigns = %{}
    doc = parse(~H|<.tooltip id="t" value="Copies the link"><button>Copy</button></.tooltip>|)

    assert root(doc, "phx-hook") == ["LanternTooltip"]
    assert root(doc, "data-placement") == ["top"]
    assert root(doc, "data-delay") == ["200"]
    assert doc |> Floki.find("[data-part=trigger] > button") |> Floki.text() == "Copy"
    assert doc |> tip() |> Floki.text() |> String.trim() == "Copies the link"
    assert doc |> tip() |> Floki.attribute("hidden") != []
  end

  # The hook adds one around text. Before that a button inside would be two tab stops.
  test "is not a tab stop itself" do
    assigns = %{}
    doc = parse(~H|<.tooltip id="t" value="Copies the link"><button>Copy</button></.tooltip>|)
    assert Floki.find(doc, "[tabindex]") == []
  end

  test "attributes reach the hook and the element around the control" do
    assigns = %{}

    doc =
      parse(~H"""
      <.tooltip id="t" value="Tip" placement="left" delay={0} class="end" data-x="1">Copy</.tooltip>
      """)

    assert root(doc, "data-placement") == ["left"]
    assert root(doc, "data-delay") == ["0"]
    assert root(doc, "class") == ["lui-tooltip-wrap end"]
    assert root(doc, "data-x") == ["1"]
  end

  test "content replaces value" do
    assigns = %{}
    doc = parse(~H|<.tooltip id="t" value="Plain">
  Copy<:content><b>Rich</b></:content>
</.tooltip>|)
    assert [_] = Floki.find(tip(doc), "b")
    refute Floki.text(doc) =~ "Plain"
  end
end
