defmodule <%= @module %>Test do
  use <%= @web %>.ConnCase

  import Phoenix.LiveViewTest

  test "shows a skeleton, then the rows", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"<%= @path %>")
    assert html =~ "Loading"
    assert render_async(view) =~ "Aspen"
  end

  test "the address holds the filter", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"<%= @path %>")
    render_async(view)

    view |> element("#<%= @id %>-tabs a", "Paused") |> render_click()
    assert_patch(view)
    html = render_async(view)
    assert html =~ "Aspen"
    refute html =~ "Birch"
  end

  test "a filter without results can be cleared", %{conn: conn} do
    filters = %{"0" => %{"field" => "name", "op" => "ilike", "value" => "zzz"}}
    {:ok, view, _html} = live(conn, ~p"<%= @path %>?#{%{filters: filters}}")
    assert render_async(view) =~ "Nothing matches"

    view |> element("a", "Clear filters") |> render_click()
    assert render_async(view) =~ "Aspen"
  end
end
