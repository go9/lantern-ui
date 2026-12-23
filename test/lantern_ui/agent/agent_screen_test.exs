defmodule LanternUI.Agent.AgentScreenTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.AgentScreen

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector), do: html |> Floki.find(selector) |> Floki.text(sep: " ") |> squish()
  defp squish(text), do: text |> String.split() |> Enum.join(" ")

  defp screen(assigns) do
    render(
      fn assigns ->
        ~H"""
        <AgentScreen.agent_screen
          id="s"
          name="Ada"
          connecting={@connecting}
          cursor={@cursor}
          recording_since={@since}
          class="mine"
          data-x="1"
        >
          <img src="/a.png" alt="" />
          <:actions><button>Teach</button></:actions>
        </AgentScreen.agent_screen>
        """
      end,
      Enum.into(assigns, %{connecting: false, cursor: nil, since: nil})
    )
  end

  test "one dialog holds the picture, the actions, and the ways in and out" do
    html = screen([])
    assert [_] = Floki.find(html, "#s.mine[data-x]")
    dialog = Floki.find(html, ~s(dialog[role="group"][aria-label="Ada's screen"]))
    assert [_] = Floki.find(dialog, "img")
    assert text(dialog, ".lui-agent-screen-actions") == "Teach"
    assert [_] = Floki.find(dialog, ~s(button[aria-label="Open Ada's screen"][data-part="open"]))
    assert [_] = Floki.find(dialog, ~s(button[aria-label="Collapse"][data-part="close"]))
    assert length(Floki.find(html, "img")) == 1
    assert text(dialog, ".lui-agent-screen-bar strong") == "Ada"
    assert text(html, ".lui-agent-screen-name") == "Ada's screen"
  end

  test "no button of its own submits a form around it" do
    assert screen([]) |> Floki.find("button[data-part]") |> Floki.attribute("type") ==
             ["button", "button"]
  end

  test "nothing to open or to point at while it connects, and screen readers hear it once" do
    html = screen(connecting: true, cursor: {10, 20})
    assert Floki.find(html, ~s([data-part="open"])) == []
    assert Floki.find(html, ".lui-agent-screen-cursor") == []
    assert text(html, ~s([role="status"])) == "Connecting to agent's screen"
    assert [_] = Floki.find(html, ~s(.lui-agent-screen-wait[aria-hidden="true"]))
  end

  test "the pointer of the agent is where the server says" do
    assert ["left: 10%; top: 20.5%"] =
             screen(cursor: {10, 20.5})
             |> Floki.find(".lui-agent-screen-cursor")
             |> Floki.attribute("style")
  end

  test "a clock runs while it is recorded" do
    html = screen(since: DateTime.add(DateTime.utc_now(), -65))
    assert text(html, ".lui-agent-screen-rec") =~ ~r"01:0[5-9]"
    assert text(html, ~s([role="status"])) == "Recording"
    assert Floki.find(screen([]), ".lui-agent-screen-rec") == []
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <AgentScreen.agent_screen
          id={nil}
          name="Ada"
          connecting={nil}
          cursor={nil}
          recording_since={nil}
          class={nil}
        />
        """
      end)

    assert [_] = Floki.find(html, "[data-part=open]")
    assert text(html, ~s([role="status"])) == ""
  end
end
