defmodule LanternUI.SidePanelTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  use LanternUI, only: [:side_panel]

  defp panel(assigns) do
    ~H"""
    <.side_panel id="props" open={@open} class="wide" aria-label="Properties">
      <.side_panel_section title="People" class="mine" data-part="people">Ada</.side_panel_section>
      <.side_panel_section>No heading</.side_panel_section>
    </.side_panel>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  test "is a named aside with its sections" do
    doc = panel(%{__changed__: nil, open: true})

    assert [{"aside", attrs, _}] = Floki.find(doc, "#props.lui-side-panel.wide")
    assert {"aria-label", "Properties"} in attrs
    assert doc |> Floki.find("h2") |> Floki.text() == "People"
    assert [_] = Floki.find(doc, "section.mine[data-part=people]")
    assert [_, _] = Floki.find(doc, "section.lui-side-panel-section")
  end

  test "shows unless open is false" do
    assert Floki.find(panel(%{__changed__: nil, open: true}), "aside[hidden]") == []
    assert [_] = Floki.find(panel(%{__changed__: nil, open: false}), "aside[hidden]")

    assigns = %{__changed__: nil}
    refute rendered_to_string(~H|<.side_panel id="p">Body</.side_panel>|) =~ "hidden"
  end
end
