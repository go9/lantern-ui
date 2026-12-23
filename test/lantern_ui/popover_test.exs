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

    for name <- ~w(data-modal data-controlled data-value data-default-value data-on-change),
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
        on_change="toggled"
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
    assert root(doc, "data-on-change") == ["toggled"]
    assert root(doc, "class") == ["lui-popover end"]
    assert root(doc, "data-x") == ["1"]
    assert Floki.attribute(doc, "[data-part=content]", "class") == ["lui-popover-panel wide"]
  end

  test "open is where it starts, or with controlled what it is" do
    for {controlled, open, default, value} <- [
          {false, false, [], []},
          {false, true, ["true"], []},
          {true, false, [], ["false"]},
          {true, nil, [], ["false"]},
          {true, true, [], ["true"]}
        ] do
      assigns = %{controlled: controlled, open: open}

      doc =
        parse(~H"""
        <.popover id="p" controlled={@controlled} open={@open}>
          <button>Filters</button><:content>Body</:content>
        </.popover>
        """)

      assert root(doc, "data-controlled") != [] == controlled
      assert root(doc, "data-default-value") == default
      assert root(doc, "data-value") == value
    end
  end
end
