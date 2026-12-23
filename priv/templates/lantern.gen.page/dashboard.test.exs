defmodule <%= @module %>Test do
  use <%= @web %>.ConnCase

  import Phoenix.LiveViewTest

  test "shows a skeleton, then the numbers", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"<%= @path %>")
    assert html =~ "Loading"
    assert render_async(view) =~ "Orders per day"
  end

  test "the address holds the period", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"<%= @path %>")
    view |> element("#period a", "7 days") |> render_click()
    assert_patch(view, ~p"<%= @path %>?days=7")
    assert has_element?(view, "#period [aria-checked=true]", "7 days")
  end
end
