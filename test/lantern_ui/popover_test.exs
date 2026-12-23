defmodule LanternUI.PopoverTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Popover
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp root(doc, name), do: Floki.attribute(doc, "#p", name)

  test "is a closed panel, named after its button" do
    assigns = %{}
    doc = parse(~H|<.popover id="p">
  <button>Filters</button><:content>Body</:content>
</.popover>|)

    assert root(doc, "phx-hook") == ["LanternOverlay"]
    assert root(doc, "data-placement") == ["bottom-start"]
    assert root(doc, "class") == ["lui-popover"]

    for name <- ~w(data-modal data-open data-on-close data-on-change),
        do: assert(root(doc, name) == [], name)

    panel = Floki.find(doc, "[data-part=content]")
    assert Floki.text(panel) =~ "Body"
    assert Floki.attribute(panel, "role") == ["dialog"]
    assert Floki.attribute(panel, "hidden") != []
    [id] = Floki.attribute(panel, "aria-labelledby")
    assert doc |> Floki.find(~s([id="#{id}"])) |> Floki.text() =~ "Filters"
  end

  test "attributes reach the hook, the panel and the element around the button" do
    assigns = %{}

    doc =
      parse(~H"""
      <.popover
        id="p"
        placement="top-end"
        modal
        on_close={Phoenix.LiveView.JS.push("closed")}
        class="wide"
        container_class="end"
        data-x="1"
      >
        <button>Filters</button>
        <:content>Body</:content>
      </.popover>
      """)

    assert root(doc, "data-placement") == ["top-end"]
    assert root(doc, "data-modal") != []
    assert [command] = root(doc, "data-on-close")
    assert command =~ "closed"
    assert root(doc, "class") == ["lui-popover end"]
    assert root(doc, "data-x") == ["1"]
    assert Floki.attribute(doc, "[data-part=content]", "class") == ["lui-popover-panel wide"]
  end

  test "open is what the server wants" do
    for {open, value} <- [{false, []}, {nil, []}, {true, ["data-open"]}] do
      assigns = %{open: open}
      doc = parse(~H|<.popover id="p" open={@open}>
  x<:content>Body</:content>
</.popover>|)
      assert root(doc, "data-open") == value
    end
  end

  test "controlled and on_change still work, with a warning" do
    for attr <- [:controlled, :on_change],
        do: :persistent_term.erase({LanternUI.Deprecated, {:popover, attr}})

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assigns = %{}

        doc =
          parse(~H"""
          <.popover id="p" controlled open on_change="toggled">
            x<:content>Body</:content>
          </.popover>
          """)

        assert root(doc, "data-open") != []
        assert root(doc, "data-on-change") == ["toggled"]
      end)

    assert log =~ "popover/1 controlled is deprecated"
    assert log =~ "popover/1 on_change is deprecated"
  end
end
