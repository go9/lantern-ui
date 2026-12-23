defmodule <%= @module %>Test do
  use <%= @web %>.ConnCase

  import Phoenix.LiveViewTest

  test "saves what changed, and only then", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"<%= @path %>")
    assert has_element?(view, "#general button[type=submit][disabled]")

    form = form(view, "#general", settings: %{name: "Globex"})
    render_change(form)
    assert has_element?(view, "#general button[type=submit]:not([disabled])")

    render_submit(form)
    assert has_element?(view, "#general input[value=Globex]")
    assert has_element?(view, "#general button[type=submit][disabled]")
  end

  test "shows an error beside the field", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"<%= @path %>")
    html = view |> form("#general", settings: %{email: "nobody"}) |> render_change()
    assert html =~ "must have an @ sign"
  end

  test "the address holds the open area", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"<%= @path %>?area=notifications")
    assert has_element?(view, "#notifications")
    refute has_element?(view, "#general")
  end
end
