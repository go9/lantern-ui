defmodule <%= @module %>Test do
  use <%= @web %>.ConnCase

  import Phoenix.LiveViewTest

  test "shows the record, then its activity", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"<%= @path %>/1")
    assert html =~ "Aspen"
    assert html =~ "Loading activity"
    assert render_async(view) =~ "Ada created it"
  end

  test "says so when the record does not exist", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"<%= @path %>/unknown")
    assert html =~ "does not exist"
  end
end
