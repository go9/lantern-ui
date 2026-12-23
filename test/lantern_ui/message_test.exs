defmodule LanternUI.MessageTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Message

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  test "defaults to the start side and a neutral bubble" do
    html =
      render(fn assigns ->
        ~H"""
        <Message.message>Hello</Message.message>
        """
      end)

    assert html =~ ~s(class="lui-message")
    assert html =~ ~s(data-align="start")
    assert html =~ ~s(class="lui-message-bubble" data-color="neutral")
    assert html =~ "Hello"
  end

  test "sits at the end in the primary color" do
    html =
      render(fn assigns ->
        ~H"""
        <Message.message align="end" color="primary">Reply</Message.message>
        """
      end)

    assert html =~ ~s(data-align="end")
    assert html =~ ~s(class="lui-message-bubble" data-color="primary")
  end

  test "renders avatar, header, and footer slots in their wrapper parts" do
    html =
      render(fn assigns ->
        ~H"""
        <Message.message>
          <:avatar>AV</:avatar>
          <:header>HEAD</:header>
          Body
          <:footer>FOOT</:footer>
        </Message.message>
        """
      end)

    assert html =~ ~s(class="lui-message-avatar")
    assert html =~ ~s(class="lui-message-header")
    assert html =~ ~s(class="lui-message-footer")
    assert html =~ "AV"
    assert html =~ "HEAD"
    assert html =~ "FOOT"
  end

  test "appends consumer class on the message row" do
    html =
      render(fn assigns ->
        ~H"""
        <Message.message class="highlight">Body</Message.message>
        """
      end)

    assert html =~ ~s(class="lui-message highlight")
  end

  test "the old tone attr still picks the bubble color" do
    # It warns once per node, and this test can run twice in one.
    :persistent_term.erase({LanternUI.Deprecated, {:message, :tone}})

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        html =
          render(fn assigns ->
            ~H"""
            <Message.message tone="primary">a</Message.message>
            <Message.message tone="surface" color="primary">b</Message.message>
            """
          end)

        assert [_] = Regex.scan(~r/data-color="primary"/, html)
        assert [_] = Regex.scan(~r/data-color="neutral"/, html)
      end)

    assert log =~ "message tone is deprecated"
  end

  test "the quote sits inside the bubble, and nil attrs keep the defaults" do
    html =
      render(fn assigns ->
        ~H"""
        <Message.message align={nil} color={nil} tone={nil} class={nil}>
          <:quote>Asked</:quote>
          Answer
        </Message.message>
        """
      end)

    assert html =~ ~s(data-align="start")
    assert html =~ ~s(data-color="neutral")

    assert ["Asked"] =
             html
             |> Floki.parse_fragment!()
             |> Floki.find(".lui-message-bubble > blockquote.lui-message-quote")
             |> Enum.map(&String.trim(Floki.text(&1)))
  end
end
