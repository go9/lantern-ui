defmodule LanternUI.ShortcutTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.Shortcut

  test "a button nobody sees, with what the caller puts on it" do
    assigns = %{}

    html =
      rendered_to_string(~H|<.shortcut id="s" key="c" phx-click="compose" phx-value-to="ada" />|)

    [button] = html |> Floki.parse_fragment!() |> Floki.find("button#s[hidden][type=button]")
    assert Floki.attribute(button, "data-key") == ["c"]
    assert Floki.attribute(button, "phx-click") == ["compose"]
    assert Floki.attribute(button, "phx-value-to") == ["ada"]
    assert Floki.attribute(button, "phx-hook") == ["LanternShortcut"]
  end

  test "the id can be nil" do
    assigns = %{}

    assert rendered_to_string(~H|<.shortcut id={nil} class={nil} key="c" />|) =~
             ~s(id="lui-shortcut-)
  end
end
