defmodule LanternUI.InventoryTest do
  use ExUnit.Case, async: true

  alias LanternUI.Inventory

  test "lists an app's components with attributes and slots, then Lantern's" do
    [app, lantern, agent] = :lantern_ui |> Inventory.render() |> String.split("## In ") |> tl()
    assert app =~ "`LanternUI.Components.Card` in `lib/lantern_ui/components/card.ex`"
    assert app =~ ~r/^- `side_panel` · .*attrs: .*id!.* · slots: inner_block!$/mu
    assert lantern =~ ~r/^- `card` · /m
    assert agent =~ ~r/^- `thinking` · /m
    refute lantern =~ "`thinking`"
    # Compiled from test/support, so not part of the app.
    refute app =~ "LanternUI.Recipes"
  end

  test "details prints one component in full, and says when there is none" do
    assert [{:ok, text}, {:error, "buton"}] = Inventory.details(:lantern_ui, ["button", "buton"])
    assert text =~ "<.button"
    assert text =~ "* `variant` (`:string`)"
  end
end
