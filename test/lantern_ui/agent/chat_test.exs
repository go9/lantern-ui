defmodule LanternUI.Agent.ChatTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.Chat

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  test "tabs, actions, messages and the place to write" do
    html =
      render(fn assigns ->
        ~H"""
        <Chat.chat id="c" label="Sales" streaming class="mine" data-x>
          <:tab active on_click="a">A</:tab>
          <:tab on_click="b">B</:tab>
          <:actions><button>New</button></:actions>
          <Chat.chat_message from="user">Hi</Chat.chat_message>
          <:composer><i>write</i></:composer>
        </Chat.chat>
        """
      end)

    assert [_] = Floki.find(html, ~s(section#c.mine[data-x][aria-label="Sales"]))
    assert ["true", "false"] = html |> Floki.find("button") |> Floki.attribute("aria-pressed")
    assert ["a", "b"] = html |> Floki.find("button") |> Floki.attribute("phx-click")
    assert [_] = Floki.find(html, ~s(#c-messages [role="log"][aria-busy="true"] .lui-message))
    assert html |> Floki.find(".lui-agent-chat-foot") |> Floki.text() == "write"
  end

  test "without tabs the label is the title" do
    title = fn html -> html |> Floki.find(".lui-agent-chat-head span") |> Floki.text() end

    assert "Sales" ==
             title.(
               render(fn assigns ->
                 ~H|<Chat.chat label="Sales"><:actions>x</:actions>Hi</Chat.chat>|
               end)
             )

    assert "" ==
             title.(
               render(fn assigns -> ~H|<Chat.chat label="Sales"><:tab>A</:tab>Hi</Chat.chat>| end)
             )
  end

  test "without a header and a foot nothing is left of them" do
    html = render(fn assigns -> ~H|<Chat.chat id="c">Nothing yet</Chat.chat>| end)
    assert Floki.find(html, ".lui-agent-chat-head, .lui-agent-chat-foot") == []
    assert [_] = Floki.find(html, ~s([role="log"][aria-busy="false"]))
  end

  test "who wrote a message is seen and heard, and an agent has a line above it" do
    html =
      render(fn assigns ->
        ~H"""
        <Chat.chat_message id="u" from="user" class="mine" data-x>Compare</Chat.chat_message>
        <Chat.chat_message id="a" title="Sales" detail="Shop data" time="4s" pending>
          Pulled
        </Chat.chat_message>
        """
      end)

    assert [_] = Floki.find(html, ~s|#u.mine[data-x]:not([data-pending]) [data-align="end"]|)
    assert html |> Floki.find("#u .lui-sr-only") |> Floki.text() == "You:"
    assert Floki.find(html, "#u .lui-message-header") == []

    assert [_] = Floki.find(html, ~s(#a[data-pending] [data-align="start"]))
    assert Floki.find(html, "#a .lui-sr-only") == []
    header = html |> Floki.find("#a .lui-message-header") |> Floki.text(sep: " ")
    assert header |> String.split() |> Enum.join(" ") == "Sales Shop data for 4s"
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <Chat.chat id={nil} label={nil} streaming={nil} class={nil}>
          <:tab active={nil} on_click={nil}>A</:tab>
          <Chat.chat_message
            id={nil}
            from={nil}
            title={nil}
            detail={nil}
            time={nil}
            pending={nil}
            class={nil}
          >
            Hi
          </Chat.chat_message>
        </Chat.chat>
        """
      end)

    assert [_] = Floki.find(html, ~s(section[aria-label="Chat"] [data-align="start"]))
    assert [_] = Floki.find(html, ~s(button[aria-pressed="false"]))
  end

  test "two of them without an id do not share one" do
    html =
      render(fn assigns ->
        ~H"""
        <Chat.chat>
          <Chat.chat_message>A</Chat.chat_message>
        </Chat.chat>
        <Chat.chat>
          <Chat.chat_message>A</Chat.chat_message>
        </Chat.chat>
        """
      end)

    ids = html |> Floki.find("[id]") |> Enum.flat_map(&Floki.attribute(&1, "id"))
    assert ids != []
    assert ids == Enum.uniq(ids)
  end

  test "a writer nobody knows is not the person" do
    html =
      render(fn assigns -> ~H|<Chat.chat_message from={"tool" <> ""}>A</Chat.chat_message>| end)

    assert [_] = Floki.find(html, ~s([data-align="start"]))
  end
end
