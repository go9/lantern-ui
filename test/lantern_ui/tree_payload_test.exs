defmodule LanternUI.TreePayloadTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  defmodule Item do
    use Phoenix.LiveComponent
    use LanternUI

    def mount(socket), do: {:ok, assign(socket, :label, "before")}
    def handle_event("own", _params, socket), do: {:noreply, assign(socket, :label, "after")}

    def render(assigns) do
      ~H"""
      <div phx-click="own" phx-target={@myself} id="own">
        <.tree_item tree={@tree} id="own-item" label={@label} />
      </div>
      """
    end
  end

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket),
      do: {:ok, assign(socket, expanded: [], current: nil, name: "Service")}

    def handle_event("expand", _params, socket), do: {:noreply, assign(socket, expanded: ["p1"])}
    def handle_event("select", _params, socket), do: {:noreply, assign(socket, current: "p1-c1")}
    def handle_event("rename", _params, socket), do: {:noreply, assign(socket, name: "App")}

    def render(assigns) do
      ~H"""
      <.tree :let={t} id="big" label="Big" expanded_ids={@expanded} current_id={@current}>
        <.tree_item :for={p <- 1..40} tree={t} id={"p#{p}"} label={"Project #{p}"}>
          <.tree_item :for={c <- 1..9} tree={t} id={"p#{p}-c#{c}"} label={"#{@name} #{c}"} />
        </.tree_item>
        <.live_component module={Item} id="item" tree={t} />
      </.tree>
      """
    end
  end

  @endpoint LanternUI.TestEndpoint
  @moduletag :capture_log

  setup do
    {:ok, view, _html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    {_ref, _topic, proxy} = view.proxy
    :erlang.trace(proxy, true, [:receive])
    %{view: view}
  end

  defp click(view, event) do
    html = render_click(view, event, %{})
    assert_received {:trace, _, :receive, %Phoenix.Socket.Reply{payload: %{diff: diff}}}
    {html, diff |> Jason.encode!() |> byte_size()}
  end

  test "a state change in a tree of 400 sends the state, not the tree", %{view: view} do
    {html, bytes} = click(view, "expand")
    assert [_] = html |> Floki.parse_document!() |> Floki.find("[aria-expanded=true]")
    assert bytes < 5_000

    {html, _bytes} = click(view, "select")
    assert [_] = html |> Floki.parse_document!() |> Floki.find("#p1-c1[aria-current]")
  end

  test "a change to the caller's own data still reaches every item", %{view: view} do
    {html, _bytes} = click(view, "rename")
    assert html |> Floki.parse_document!() |> Floki.find("[data-label^=App]") |> length() == 360
    refute html =~ "Service"
  end

  test "an item in a LiveComponent follows the component's own data", %{view: view} do
    click(view, "expand")
    assert view |> element("#own") |> render_click() =~ ~s(data-label="after")
  end
end
