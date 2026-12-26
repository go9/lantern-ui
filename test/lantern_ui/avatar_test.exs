defmodule LanternUI.AvatarTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Avatar

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  test "renders size, shape, root part, and inner content" do
    html =
      render(fn assigns ->
        ~H"""
        <Avatar.avatar size="lg" shape="square">CN</Avatar.avatar>
        """
      end)

    assert html =~ ~s(class="lui-avatar")
    assert html =~ ~s(data-part="avatar")
    assert html =~ ~s(data-size="lg")
    assert html =~ ~s(data-shape="square")
    assert html =~ "CN"
  end

  test "appends consumer class after the base class" do
    html =
      render(fn assigns ->
        ~H"""
        <Avatar.avatar class="ring-2">A</Avatar.avatar>
        """
      end)

    assert html =~ ~s(class="lui-avatar ring-2")
  end

  test "shows the initials when there is no content" do
    assert render(fn assigns -> ~H'<Avatar.avatar initials="AL" />' end) =~ "AL"
  end

  test "flush is on the avatar, and not there without it" do
    assert render(fn assigns -> ~H'<Avatar.avatar flush initials="AL" />' end) =~ "data-flush"
    refute render(fn assigns -> ~H'<Avatar.avatar flush={nil} />' end) =~ "data-flush"
  end

  test "a photo fills the shape, and no size means md" do
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/\.lui-avatar > img \{[^}]*object-fit: cover;/
    assert css =~ ~r/\.lui-avatar \{[^}]*width: 2\.5rem;[^}]*border-radius: 999px;/
  end
end
