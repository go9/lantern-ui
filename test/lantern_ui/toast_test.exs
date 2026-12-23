defmodule LanternUI.ToastTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest

  defp group(assigns) do
    ~H"""
    <.toast_group
      id={assigns[:id]}
      placement={assigns[:placement]}
      max={assigns[:max]}
      flash={assigns[:flash]}
      class={assigns[:class]}
      data-x="1"
    />
    """
  end

  defp doc(extra), do: render_component(&group/1, extra) |> Floki.parse_fragment!()
  defp root(doc, name), do: doc |> Floki.find("[data-x]") |> Floki.attribute(name)

  test "every optional attribute may be nil" do
    doc = doc([])
    assert ["lui-toasts-" <> _ = id] = root(doc, "id")
    assert root(doc, "data-placement") == ["top-right"]
    assert root(doc, "data-max") == ["3"]
    assert root(doc, "class") == ["lui-toasts"]
    assert Floki.find(doc, ".lui-toast") == []
    assert Floki.find(doc, "##{id}-client[phx-update=ignore]") != []
    assert root(doc([]), "id") != [id], "a second group has an id of its own"
  end

  test "attributes reach the stack, and max stays between 1 and 10" do
    doc = doc(id: "alerts", placement: "bottom-left", max: 99, class: "mine")
    assert root(doc, "id") == ["alerts"]
    assert Floki.find(doc, "#alerts-client") != []
    assert root(doc, "data-placement") == ["bottom-left"]
    assert root(doc, "data-max") == ["10"]
    assert root(doc, "class") == ["lui-toasts mine"]
    assert root(doc(max: 0), "data-max") == ["1"]
  end

  test "the script gets the name of the close button from the server" do
    assert root(doc([]), "data-close") == ["Close notification"]
  end

  test "flashes are cards with a close button that clears them" do
    for flash <- [%{"info" => "Saved", "error" => "Failed"}, %{"info" => "Saved"}] do
      doc = doc(flash: flash)
      cards = Floki.find(doc, ".lui-toast")
      assert length(cards) == map_size(flash)

      for card <- cards do
        [key] = Floki.attribute(card, "data-flash-key")
        assert Floki.attribute(card, "data-kind") == [key]
        assert Floki.text(Floki.find(card, ".lui-toast-message")) == flash[key]

        assert [{"button", attrs, _}] = Floki.find(card, "button")
        attrs = Map.new(attrs)
        assert attrs["type"] == "button"
        assert attrs["aria-label"] == "Close notification"
        assert attrs["phx-click"] == "lv:clear-flash"
        assert attrs["phx-value-key"] == key
      end
    end
  end

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket), do: {:ok, assign(socket, :placement, "top-right")}

    def handle_event("move", _params, socket),
      do: {:noreply, assign(socket, :placement, "bottom-right")}

    def render(assigns) do
      ~H"""
      <button phx-click="move">Move</button>
      <.toast_group placement={@placement} />
      """
    end
  end

  @endpoint LanternUI.TestEndpoint

  test "a patch keeps the ids, so the hook and its toasts stay" do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    moved = view |> element("button", "Move") |> render_click()

    [id] = html |> Floki.parse_document!() |> Floki.attribute("[phx-hook=LanternToast]", "id")
    doc = Floki.parse_document!(moved)
    assert Floki.find(doc, "##{id}[phx-hook=LanternToast]") != []
    assert Floki.find(doc, "##{id}-client[phx-update=ignore]") != []

    assert moved =~ ~s(data-placement="bottom-right")
  end
end
