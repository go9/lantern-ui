defmodule LanternUI.Agent.AgentAvatarTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.AgentAvatar

  defp avatar(assigns) do
    assigns =
      Enum.into(assigns, %{__changed__: nil, id: "a", state: "idle", seed: nil, size: "md"})

    ~H"""
    <AgentAvatar.agent_avatar id={@id} name={@name} state={@state} seed={@seed} size={@size} />
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp value(html, name), do: html |> Floki.attribute("span", name) |> hd()

  # Numbers from the original's own code, which grows a marble from a name.
  @original [
    {"Scoop Ops", 4.388738935813308, 145},
    {"  scoop ops ", 4.388738935813308, 145},
    {"Émile 🍦", 51.06808193959296, 258},
    {"", 58.69861275423318, 145},
    {"Ada", 72.6461278507486, 262}
  ]

  test "a name grows the same marble as in the original" do
    for {name, seed, hue} <- @original do
      html = avatar(name: name)
      assert_in_delta html |> value("data-seed") |> String.to_float(), seed, 1.0e-9
      assert value(html, "style") =~ " #{hue});"
    end
  end

  test "the colors are five times red, green and blue from 0 to 1" do
    for {name, _, _} <- @original do
      colors = avatar(name: name) |> value("data-colors") |> String.split()
      assert length(colors) == 15
      assert Enum.all?(colors, &(String.to_float(&1) >= 0 and String.to_float(&1) <= 1))
    end
  end

  test "a seed keeps the marble when the name changes" do
    marble = &{value(&1, "data-seed"), value(&1, "data-colors")}
    assert marble.(avatar(name: "Ada", seed: "7")) == marble.(avatar(name: "Grace", seed: "7"))
    assert marble.(avatar(name: "Ada")) != marble.(avatar(name: "Grace"))
  end

  test "screen readers hear one picture with the name, and the state when there is one" do
    assert value(avatar(name: "Ada"), "role") == "img"
    assert value(avatar(name: "Ada"), "aria-label") == "Ada"
    assert value(avatar(name: "Ada", state: "working"), "aria-label") == "Ada, working"
    assert value(avatar(name: "Ada", state: "waiting"), "aria-label") == "Ada, waiting"
    assert value(avatar(name: "Ada", state: "lost"), "aria-label") == "Ada"
  end

  test "every optional attribute accepts nil" do
    html = avatar(name: "Ada", id: nil, state: nil, size: nil)
    assert value(html, "data-state") == "idle"
    assert value(html, "data-size") == "md"
    assert value(html, "aria-label") == "Ada"
    assert value(html, "id") != ""
  end
end
