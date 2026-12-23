defmodule LanternUI.MessageScrollerTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.MessageScroller

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  test "renders the accessible follow-aware scroller" do
    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller id="messages">Transcript</MessageScroller.message_scroller>
        """
      end)

    assert html =~ ~s(id="messages")
    assert html =~ ~s(phx-hook="LanternMessageScroller")
    assert html =~ ~s(role="region")
    assert html =~ ~s(aria-label="Messages")
    assert html =~ ~s(tabindex="0")
    assert html =~ ~s(role="log")
    assert html =~ ~s(aria-live="polite")
    assert html =~ ~s(aria-relevant="additions")
    assert html =~ ~s(aria-busy="false")
    assert html =~ ~s(data-follow="true")
    # A native button named by its text; CSS hides it until data-active is true.
    assert html =~ ~r/<button[^>]*data-active="false"/
    assert html =~ "Jump to latest"
  end

  test "a button loads earlier messages, only when there are some" do
    html =
      render(fn assigns ->
        ~H|<MessageScroller.message_scroller id="m" on_earlier="earlier">x</MessageScroller.message_scroller>|
      end)

    assert [button] =
             Floki.find(Floki.parse_fragment!(html), "[role=log] button[data-part=earlier]")

    assert Floki.attribute(button, "phx-click") == ["earlier"]
    assert Floki.text(button) =~ "Earlier messages"

    html =
      render(fn assigns ->
        ~H|<MessageScroller.message_scroller id="m" on_earlier={false}>x</MessageScroller.message_scroller>|
      end)

    assert Floki.find(Floki.parse_fragment!(html), "[data-part=earlier]") == []
  end

  test "renders follow and peek data attributes" do
    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller id="messages" follow peek={72}>
          Transcript
        </MessageScroller.message_scroller>
        """
      end)

    assert html =~ ~s(data-follow="true")
    assert html =~ ~s(data-peek="72")
  end

  test "on_seen is opt-in and names the event on the hook root" do
    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller id="a" on_seen="seen">x</MessageScroller.message_scroller>
        <MessageScroller.message_scroller id="b">x</MessageScroller.message_scroller>
        """
      end)

    assert html =~ ~s(id="a" class="lui-message-scroller" phx-hook="LanternMessageScroller")
    assert [_] = Regex.scan(~r/data-on-seen="seen"/, html)
  end

  test "message_scroller_item renders optional identity and anchor data" do
    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller_item message_id="m-1" scroll_anchor>
          Message
        </MessageScroller.message_scroller_item>
        """
      end)

    assert html =~ ~s(class="lui-message-scroller-item")
    assert html =~ ~s(data-message-id="m-1")
    assert html =~ "data-scroll-anchor"
  end

  test "message_scroller_item omits the scroll anchor when not set" do
    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller_item>Message</MessageScroller.message_scroller_item>
        """
      end)

    refute html =~ "data-scroll-anchor"
  end

  test "follow, busy and label hold their defaults when nil, and switch when set" do
    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller id="a" follow={nil} busy={nil} label={nil} peek={nil}>
          x
        </MessageScroller.message_scroller>
        """
      end)

    assert html =~ ~s(data-follow="true")
    assert html =~ ~s(aria-busy="false")
    assert html =~ ~s(aria-label="Messages")

    html =
      render(fn assigns ->
        ~H"""
        <MessageScroller.message_scroller id="b" follow={false} busy label="Support">
          x
        </MessageScroller.message_scroller>
        """
      end)

    assert html =~ ~s(data-follow="false")
    assert html =~ ~s(aria-busy="true")
    assert html =~ ~s(aria-label="Support")
  end
end
