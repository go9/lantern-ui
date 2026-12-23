defmodule LanternUI.CollapsibleTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  alias LanternUI.Components.Collapsible

  defp details(attrs) do
    assigns = %{attrs: attrs}

    ~H"""
    <Collapsible.collapsible {@attrs}>
      <:header>Advanced</:header>
      Timeout
    </Collapsible.collapsible>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  test "one summary line and the content, open or closed" do
    for open <- [true, false, nil] do
      html = details(open: open)
      assert Floki.attribute(html, "details", "open") != [] == (open == true)
      assert html |> Floki.find("details > summary") |> Floki.text() =~ "Advanced"
      assert html |> Floki.find("details > div") |> Floki.text() =~ "Timeout"
    end
  end

  # test/qa/patch.mjs opens one in a browser, patches it and drops the socket.
  test "a patch leaves `open` to the reader" do
    [mounted] = Floki.attribute(details([]), "details", "phx-mounted")
    assert Jason.decode!(mounted) == [["ignore_attrs", %{"attrs" => ["open"]}]]
  end

  # test/js/behaviours_test.mjs covers what the name does in the browser.
  test "remember, class and the rest" do
    html = details(remember: "history", class: "wide", id: "x")
    assert Floki.attribute(html, "#x", "data-lantern-persist") == ["history"]
    assert Floki.attribute(html, "#x", "class") == ["lui-accordion wide"]
    assert Floki.attribute(details(remember: nil, class: nil), "data-lantern-persist") == []
  end
end
