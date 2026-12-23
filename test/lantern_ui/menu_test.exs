defmodule LanternUI.MenuTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import ExUnit.CaptureLog
  import LanternUI.Components.Menu
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp item(doc, name), do: Floki.attribute(doc, "[data-part=menu] [role=menuitem]", name)

  describe "menubar/1" do
    test "is a named row of buttons, each with its own hidden list" do
      assigns = %{}

      doc =
        parse(~H"""
        <.menubar id="bar" label="Document" class="wide" data-x="1">
          <.menubar_menu id="file" label="File" class="tall" data-y="2">
            <.menu_item phx-click="new">New</.menu_item>
          </.menubar_menu>
          <.menubar_menu id="edit" label="Edit" disabled>
            <.menu_item>Undo</.menu_item>
          </.menubar_menu>
        </.menubar>
        """)

      assert [_] = Floki.find(doc, "#bar.lui-menubar.wide[role=menubar][data-x='1']")
      assert Floki.attribute(doc, "#bar", "aria-label") == ["Document"]
      assert Floki.attribute(doc, "#bar", "phx-hook") == ["LanternMenubar"]
      assert [_] = Floki.find(doc, "[data-y='2'] > #file-trigger")

      for id <- ~w(file edit) do
        button = Floki.find(doc, "button##{id}-trigger[role=menuitem]")
        assert Floki.attribute(button, "aria-haspopup") == ["menu"]
        assert Floki.attribute(button, "aria-expanded") == ["false"]
        assert Floki.attribute(button, "aria-controls") == ["#{id}-menu"]

        list = Floki.find(doc, "##{id}-menu[role=menu][hidden]")
        assert Floki.attribute(list, "aria-labelledby") == ["#{id}-trigger"]
      end

      assert Floki.attribute(doc, "#file-menu", "class") == ["lui-dropdown-menu tall"]
      assert Floki.attribute(doc, "#edit-trigger", "disabled") != []
      assert Floki.attribute(doc, "#file-trigger", "disabled") == []
    end
  end

  describe "menu_item/1 and menu_separator/1" do
    test "an item is a button, or a link when it goes somewhere" do
      assigns = %{}

      doc =
        parse(~H"""
        <div data-part="menu">
          <.menu_item phx-click="new" class="mine">New</.menu_item>
          <.menu_item navigate="/a">A</.menu_item>
          <.menu_item patch="/b">B</.menu_item>
          <.menu_item href="/c" target="_blank">C</.menu_item>
          <.menu_separator />
        </div>
        """)

      assert doc |> Floki.find("[role=menuitem]") |> Enum.map(&elem(&1, 0)) == ~w(button a a a)
      assert item(doc, "href") == ~w(/a /b /c)
      assert item(doc, "target") == ["_blank"]
      assert item(doc, "tabindex") == ~w(-1 -1 -1 -1)
      assert hd(item(doc, "class")) == "lui-dropdown-item mine"
      assert [_] = Floki.find(doc, "[role=separator]")
    end

    test "disabled and color" do
      assigns = %{none: nil}

      doc =
        parse(~H"""
        <div data-part="menu">
          <.menu_item disabled>Off</.menu_item>
          <.menu_item navigate="/a" disabled>Off</.menu_item>
          <.menu_item color="danger">Delete</.menu_item>
          <.menu_item color={@none} disabled={@none} class={@none} navigate={@none}>Plain</.menu_item>
        </div>
        """)

      assert [_] = Floki.find(doc, "button[disabled]")
      assert [_] = Floki.find(doc, "a[data-disabled][aria-disabled=true]")
      assert item(doc, "href") == []
      assert doc |> Floki.find("[data-danger]") |> Floki.text() |> String.trim() == "Delete"
    end
  end

  test "menu/1 is a dropdown, with a warning" do
    :persistent_term.erase({LanternUI.Deprecated, :menu})

    log =
      capture_log(fn ->
        assigns = %{}

        doc =
          parse(~H"""
          {apply(LanternUI.Components.Menu, :menu, [
            %{
              __changed__: nil,
              id: "m",
              label: "File",
              disabled: true,
              placement: "bottom-end",
              class: "list",
              trigger_class: "button",
              rest: %{"data-x": "1"},
              trigger: [],
              inner_block: []
            }
          ])}
          """)

        root = Floki.find(doc, "#m[data-x='1']")
        assert Floki.attribute(root, "phx-hook") == ["LanternDropdown"]
        assert Floki.attribute(root, "data-placement") == ["bottom-end"]
        assert Floki.text(Floki.find(root, "button.button[disabled]")) =~ "File"
        assert Floki.attribute(root, "[role=menu]", "class") == ["lui-dropdown-menu list"]
      end)

    assert log =~ "menu/1 is deprecated"
  end
end
