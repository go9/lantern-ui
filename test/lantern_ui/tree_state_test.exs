defmodule LanternUI.TreeStateTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket),
      do: {:ok, assign(socket, expanded: ["a"], current: nil, label: "one")}

    def handle_event("assign", params, socket) do
      {:noreply,
       assign(socket, Enum.map(params, fn {k, v} -> {String.to_existing_atom(k), v} end))}
    end

    def render(assigns) do
      ~H"""
      <.tree id="first" label="First" expanded_ids={@expanded} current_id={@current}>
        <.tree_item id="a" label="A">
          <:trailing>
            <.tree id="inner" label="Inner"><.tree_item id="i" label="I" /></.tree>
          </:trailing>
          <.tree_item id="a1" label={@label}><.tree_item id="a11" label="A11" /></.tree_item>
        </.tree_item>
        <.tree_item id="b" label="B"><.tree_item id="b1" label="B1" /></.tree_item>
      </.tree>
      <.tree id="second" label="Second" expanded_ids={["d"]} current_id="d">
        <.tree_item id="c" label="C"><.tree_item id="c1" label="C1" /></.tree_item>
        <.tree_item id="d" label="D"><.tree_item id="d1" label="D1" /></.tree_item>
      </.tree>
      """
    end
  end

  @endpoint LanternUI.TestEndpoint
  @moduletag :capture_log

  setup do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    %{view: view, html: html}
  end

  defp ids(html, attr),
    do: html |> Floki.parse_document!() |> Floki.find(attr) |> Floki.attribute("id")

  defp expanded(html), do: ids(html, "[aria-expanded=true]")

  test "each tree reads its own state", %{html: html} do
    assert expanded(html) == ["a", "d"]
    assert ids(html, "[aria-current]") == ["d"]
    assert ids(html, "[tabindex='0']") == ["a", "i", "d"]
  end

  test "items follow the tree when only the tree's state changes", %{view: view} do
    html = render_click(view, "assign", %{expanded: ["b", "a1"], current: "b"})
    assert expanded(html) == ["a1", "b", "d"]
    assert ids(html, "[aria-current]") == ["b", "d"]
  end

  test "a change to one item leaves the others alone", %{view: view} do
    render_click(view, "assign", %{expanded: ["a", "a1"]})
    html = render_click(view, "assign", %{label: "two"})
    assert html =~ "two"
    assert expanded(html) == ["a", "a1", "d"]
    assert ids(html, "[tabindex='0']") == ["a", "i", "d"]
  end
end
