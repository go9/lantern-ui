defmodule LanternUI.BrowserStorageTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.BrowserStorage

  test "says which value to send to which event" do
    assigns = %{}

    [el] =
      ~H|<.browser_storage key="news:7" on_load="kept" phx-target="#news" />|
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.find("span[hidden]")

    assert Floki.attribute(el, "id") == ["lui-store-news:7"]
    assert Floki.attribute(el, "phx-hook") == ["LanternBrowserStorage"]
    assert Floki.attribute(el, "data-key") == ["news:7"]
    assert Floki.attribute(el, "data-on-load") == ["kept"]
    assert Floki.attribute(el, "phx-target") == ["#news"]
  end

  test "store sends the value, also nil" do
    for value <- [["a"], nil] do
      socket = LanternUI.store(%Phoenix.LiveView.Socket{}, "news:7", value)

      assert [["lantern:store", %{key: "news:7", value: ^value}]] =
               socket.private.live_temp.push_events
    end
  end
end
