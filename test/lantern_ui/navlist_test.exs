defmodule LanternUI.NavlistTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  use LanternUI, only: [:navlist]

  defp doc(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "the heading names the nav, and an aria-label of your own wins" do
    assigns = %{__changed__: nil}

    assert doc(~H|<.navlist heading="Workspace">x</.navlist>|)
           |> Floki.attribute("nav", "aria-label") == ["Workspace"]

    assert doc(~H|<.navlist heading="Workspace" aria-label="Main">x</.navlist>|)
           |> Floki.attribute("nav", "aria-label") == ["Main"]
  end

  test "a link when it has an address, else a button" do
    assigns = %{__changed__: nil}

    for {link, kind} <- [
          {~H|<.navlink navigate="/a" active>A</.navlink>|, ["redirect"]},
          {~H|<.navlink patch="/a" active>A</.navlink>|, ["patch"]},
          {~H|<.navlink href="/a" active>A</.navlink>|, []}
        ] do
      link = doc(link)
      assert Floki.attribute(link, "a", "href") == ["/a"]
      assert Floki.attribute(link, "a", "data-phx-link") == kind
      assert Floki.attribute(link, "a", "aria-current") == ["page"]
    end

    assert [_] = Floki.find(doc(~H|<.navlink navigate="/a" icon="home">A</.navlink>|), "a > svg")

    button = doc(~H|<.navlink phx-click="invite">Invite</.navlink>|)
    assert Floki.attribute(button, "button", "phx-click") == ["invite"]
    assert Floki.attribute(button, "button", "aria-current") == []

    current = doc(~H|<.navlink active phx-click="show">Now</.navlink>|)
    assert Floki.attribute(current, "button", "aria-current") == ["page"]
  end

  test "a group is open when one of its items is active, or when you say so" do
    for {active?, expanded?, open?} <- [
          {false, false, false},
          {true, false, true},
          {false, true, true}
        ] do
      assigns = %{__changed__: nil, active?: active?, expanded?: expanded?}

      group =
        doc(~H"""
        <.navlink expanded={@expanded?}>
          Settings
          <:item navigate="/general" active={@active?}>General</:item>
          <:item navigate="/team">Team</:item>
        </.navlink>
        """)

      assert Floki.find(group, "details[open]") != [] == open?
      assert Floki.attribute(group, "a", "href") == ["/general", "/team"]
      assert length(Floki.find(group, "a[aria-current=page]")) == if(active?, do: 1, else: 0)
      # The browser owns `open` from here on.
      assert Floki.attribute(group, "details", "phx-mounted") |> hd() =~ "ignore_attrs"
    end
  end
end
