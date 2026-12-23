defmodule LanternUI.TreeTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Tree

  @hook_owned ["tabindex", "aria-selected"]

  defmodule ImportFixture do
    use Phoenix.Component
    use LanternUI, only: [:tree]

    def representative(assigns) do
      ~H"""
      <.tree
        :let={t}
        id="envs"
        label="Environments"
        current_id="prod-api"
        expanded_ids={["prod"]}
        on_select="tree_select"
        on_toggle="tree_toggle"
        class="root-extra"
        data-testid="tree"
      >
        <.tree_item tree={t} id="prod" label="Production" class="item-extra" data-testid="prod">
          <:icon><span class="prod-icon">P</span></:icon>
          <:trailing>2</:trailing>
          <.tree_item tree={t} id="prod-api" label="api" />
          <.tree_item tree={t} id="prod-web" label="web" disabled />
        </.tree_item>
        <.tree_item tree={t} id="staging" label="Staging" state="error">
          <:trailing>failed</:trailing>
        </.tree_item>
      </.tree>
      """
    end
  end

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  defp basic(assigns) do
    ~H"""
    <Tree.tree :let={t} id="envs" label="Environments" current_id="prod-api" expanded_ids={["prod"]}>
      <Tree.tree_item tree={t} id="prod" label="Production">
        <Tree.tree_item tree={t} id="prod-api" label="api" />
        <Tree.tree_item tree={t} id="prod-web" label="web" />
      </Tree.tree_item>
      <Tree.tree_item tree={t} id="staging" label="Staging" />
    </Tree.tree>
    """
  end

  describe "registry and import surface" do
    test "use LanternUI imports tree/1 and tree_item/1" do
      assert LanternUI.__components__()[:tree] == Tree
      assert {:tree, 1} in Tree.__info__(:functions)
      assert {:tree_item, 1} in Tree.__info__(:functions)
      assert {:representative, 1} in ImportFixture.__info__(:functions)
    end

    test "representative call renders after changing only the importer" do
      html = render(&ImportFixture.representative/1)
      doc = Floki.parse_fragment!(html)

      root = Floki.find(doc, "#envs")
      assert Floki.attribute(root, "class") == ["lui-tree root-extra"]
      assert Floki.attribute(root, "role") == ["tree"]
      assert Floki.attribute(root, "aria-label") == ["Environments"]
      assert Floki.attribute(root, "phx-hook") == ["LanternTree"]
      assert Floki.attribute(root, "data-on-select") == ["tree_select"]
      assert Floki.attribute(root, "data-on-toggle") == ["tree_toggle"]
      assert Floki.attribute(root, "data-testid") == ["tree"]

      prod = Floki.find(doc, "#prod")
      assert Floki.attribute(prod, "class") == ["lui-tree-item item-extra"]
      assert Floki.attribute(prod, "data-testid") == ["prod"]
      assert html =~ "prod-icon"
    end
  end

  describe "WAI-ARIA structure and controlled state" do
    test "renders tree, treeitem, and group roles with parentage" do
      html = render(&basic/1)
      doc = Floki.parse_fragment!(html)

      assert Floki.attribute(Floki.find(doc, "#envs"), "role") == ["tree"]
      assert Floki.attribute(Floki.find(doc, "#prod"), "role") == ["treeitem"]
      assert Floki.attribute(Floki.find(doc, "#prod"), "aria-expanded") == ["true"]
      assert Floki.attribute(Floki.find(doc, "#prod"), "data-part") == ["item"]

      group = Floki.find(doc, "#prod [data-part=group]")
      assert Floki.attribute(group, "role") == ["group"]
      assert Floki.attribute(group, "hidden") == []

      assert Floki.find(doc, "#staging [data-part=group]") == []
      assert Floki.attribute(Floki.find(doc, "#staging"), "aria-expanded") == []
    end

    test "current is aria-current, not implied by expansion or focus" do
      html = render(&basic/1)
      doc = Floki.parse_fragment!(html)

      assert Floki.attribute(Floki.find(doc, "#prod-api"), "aria-current") == ["true"]
      assert Floki.attribute(Floki.find(doc, "#prod-api"), "tabindex") == ["0"]
      assert Floki.attribute(Floki.find(doc, "#prod"), "aria-current") == []
      assert Floki.attribute(Floki.find(doc, "#prod"), "tabindex") == ["-1"]
      assert Floki.attribute(Floki.find(doc, "#staging"), "aria-current") == []
    end

    test "collapsed groups stay in the DOM and are hidden" do
      html =
        render(fn assigns ->
          ~H"""
          <Tree.tree :let={t} id="envs" label="Environments" expanded_ids={[]}>
            <Tree.tree_item tree={t} id="prod" label="Production">
              <Tree.tree_item tree={t} id="prod-api" label="api" />
            </Tree.tree_item>
          </Tree.tree>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert Floki.attribute(Floki.find(doc, "#prod"), "aria-expanded") == ["false"]
      assert Floki.attribute(Floki.find(doc, "#prod [data-part=group]"), "hidden") == ["hidden"]
      assert Floki.find(doc, "#prod-api") != []
    end

    test "a disabled item is never the tab stop, first or current" do
      html =
        render(fn assigns ->
          ~H"""
          <Tree.tree :let={t} :for={current <- [nil, "off"]} id="envs" label="E" current_id={current}>
            <Tree.tree_item tree={t} id="off" label="Off" disabled />
            <Tree.tree_item tree={t} id="on" label="On" />
          </Tree.tree>
          """
        end)

      assert html |> Floki.parse_fragment!() |> Floki.find("#off[tabindex='0']") == []
    end

    test "tree_item without the tree state is a compile warning" do
      assert %{required: true} =
               Enum.find(Tree.__components__()[:tree_item].attrs, &(&1.name == :tree))
    end

    test "a trailing-only item is a leaf even when the slot is used" do
      html =
        render(fn assigns ->
          ~H"""
          <Tree.tree :let={t} id="envs" label="Environments">
            <Tree.tree_item tree={t} id="replica" label="replica" state="error">
              <:trailing>unreachable</:trailing>
            </Tree.tree_item>
          </Tree.tree>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert Floki.attribute(Floki.find(doc, "#replica"), "aria-expanded") == []
      assert Floki.find(doc, "#replica [data-part=group]") == []
      assert html =~ "unreachable"
    end

    test "icon and trailing slots do not hide real nested children" do
      html = render(&ImportFixture.representative/1)
      doc = Floki.parse_fragment!(html)
      assert Floki.attribute(Floki.find(doc, "#prod"), "aria-expanded") == ["true"]
      assert Floki.find(doc, "#prod-api") != []
      assert Floki.attribute(Floki.find(doc, "#staging"), "aria-expanded") == []
    end

    test "disabled and error state land on the item" do
      html = render(&ImportFixture.representative/1)
      doc = Floki.parse_fragment!(html)
      assert Floki.attribute(Floki.find(doc, "#prod-web"), "aria-disabled") == ["true"]
      assert Floki.attribute(Floki.find(doc, "#staging"), "data-state") == ["error"]
      assert html =~ "failed"
    end

    test "the empty slot stands beside the tree, and CSS shows it only without items" do
      doc = fn ids ->
        render(
          fn assigns ->
            ~H"""
            <Tree.tree :let={t} id="x" label="X" class="mine">
              <Tree.tree_item :for={id <- @ids} tree={t} id={id} label={id} />
              <:empty>No files</:empty>
            </Tree.tree>
            """
          end,
          %{ids: ids}
        )
        |> Floki.parse_fragment!()
      end

      assert doc.(~w(a b)) |> Floki.find("#x[role=tree] [role=treeitem]") |> length() == 2

      for ids <- [[], ~w(a b)] do
        empty = Floki.find(doc.(ids), "#x + .lui-tree-empty")
        assert Floki.text(empty) =~ "No files"
        assert Floki.attribute(empty, "class") == ["lui-tree-empty mine"]
      end

      css = File.read!("assets/css/lantern_ui.css")

      assert css =~ """
             .lui-tree:has(.lui-tree-item) + .lui-tree-empty,
             .lui-tree:not(:has(.lui-tree-item)):has(+ .lui-tree-empty) { display: none; }
             """
    end

    test "only a tree with no current item is a tab stop itself, until the hook takes over" do
      tab_stops = fn current ->
        render(
          fn assigns ->
            ~H"""
            <Tree.tree :let={t} id="x" label="X" current_id={@current} expanded_ids={nil}>
              <Tree.tree_item tree={t} id="a" label="A" disabled={nil} state={nil} />
            </Tree.tree>
            """
          end,
          %{current: current}
        )
        |> Floki.parse_fragment!()
        |> Floki.find("[tabindex='0']")
        |> Enum.flat_map(&Floki.attribute(&1, "id"))
      end

      assert tab_stops.(nil) == ["x"]
      assert tab_stops.("a") == ["a"]
    end

    test "consumer classes merge base-first and rest attrs pass through" do
      html = render(&ImportFixture.representative/1)
      assert html =~ ~s(class="lui-tree root-extra")
      assert html =~ ~s(class="lui-tree-item item-extra")
      assert html =~ ~s(data-testid="prod")
    end

    test "passes the structural ARIA conformance gate" do
      html = render(&basic/1)
      assert ARIAConformance.audit(html, hook_owned: @hook_owned) == []
    end
  end

  describe "CSS tokens" do
    test "bundled CSS styles connectors through lantern tree tokens" do
      css = File.read!("assets/css/lantern_ui.css")
      assert css =~ ".lui-tree"
      assert css =~ ".lui-tree-group"
      assert css =~ "--lantern-tree-indent"
      assert css =~ "--lantern-tree-connector"
      theme = File.read!("assets/css/lantern_ui_theme.css")
      assert theme =~ "--lantern-tree-indent: var(--lantern-space-lg);"
      assert theme =~ "--lantern-tree-connector: var(--lantern-border);"
    end
  end

  test "checkboxes, links, columns and a field in place of the label" do
    doc =
      render(fn assigns ->
        ~H"""
        <Tree.tree :let={t} id="files" label="Files" on_check="check" remember="files">
          <Tree.tree_item tree={t} id="lib" label="lib" checked={:mixed} parent />
          <Tree.tree_item tree={t} id="a.ex" label="a.ex" checked={false} mono patch="/a">
            <:trailing width="3rem">2</:trailing>
            <:trailing>ok</:trailing>
          </Tree.tree_item>
          <Tree.tree_item tree={t} id="b.ex" label="b.ex">
            <:input><input value="b.ex" aria-label="Name" /></:input>
          </Tree.tree_item>
        </Tree.tree>
        """
      end)
      |> Floki.parse_document!()

    assert Floki.attribute(doc, "#lib", "aria-checked") == ["mixed"]
    assert Floki.attribute(doc, "#lib", "aria-expanded") == ["false"]
    assert Floki.attribute(doc, "[id='a.ex']", "aria-checked") == ["false"]
    assert Floki.attribute(doc, "[id='b.ex']", "aria-checked") == []
    assert length(Floki.find(doc, "[data-part=check]")) == 2
    assert Floki.attribute(doc, "a[data-mono][data-phx-link=patch]", "href") == ["/a"]
    assert Floki.attribute(doc, ".lui-tree-trailing", "style") |> hd() == "width: 3rem"
    assert doc |> Floki.find("[id='b.ex'] [data-part=label]") == []

    assert Floki.attribute(doc, "ul", "data-on-check") == ["check"]
    assert Floki.attribute(doc, "ul", "data-remember") == ["files"]
  end
end
