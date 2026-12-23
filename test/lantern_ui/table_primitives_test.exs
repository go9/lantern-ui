defmodule LanternUI.TablePrimitivesTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Badge
  alias LanternUI.Components.Pagination
  alias LanternUI.Components.Table
  alias LanternUI.Components.Tabs

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "badge/1" do
    test "renders color/variant/size data attrs" do
      html =
        render(fn assigns ->
          ~H"""
          <Badge.badge color="success" variant="soft" size="sm">Shipped</Badge.badge>
          """
        end)

      assert html =~ ~s(data-color="success")
      assert html =~ ~s(data-variant="soft")
      assert html =~ ~s(data-size="sm")
      assert html =~ "Shipped"
    end

    test "accepts the semantic promo color" do
      html =
        render(fn assigns ->
          ~H"""
          <Badge.badge color="promo" variant="soft">New</Badge.badge>
          """
        end)

      assert html =~ ~s(data-color="promo")
      assert html =~ "New"
    end
  end

  describe "table family" do
    test "table_placeholder_row is imported with the table family" do
      assert {:table_placeholder_row, 1} in LanternUI.__component_imports__(Table)
    end

    test "renders head cols, body rows, selected state" do
      html =
        render(fn assigns ->
          ~H"""
          <Table.table>
            <Table.table_head>
              <:col>Name</:col>
              <:col class="lui-th-num">Total</:col>
            </Table.table_head>
            <Table.table_body>
              <Table.table_row selected>
                <:cell>Ada</:cell>
                <:cell class="lui-td-num">$42</:cell>
              </Table.table_row>
            </Table.table_body>
          </Table.table>
          """
        end)

      assert html =~ ~s(<table class="lui-table")
      assert html =~ ~s(scope="col")
      assert html =~ "lui-th-num"
      assert html =~ "lui-tr-selected"
      assert html =~ "lui-td-num"
      assert html =~ "Ada"
    end

    test "placeholder row is a real add control, not a disabled fake record" do
      html =
        render(fn assigns ->
          ~H"""
          <Table.table>
            <Table.table_head>
              <:col>Name</:col>
              <:col>Kind</:col>
            </Table.table_head>
            <Table.table_body>
              <Table.table_placeholder_row colspan={2} label="Add entity" kbd="A" phx-click="add" />
            </Table.table_body>
          </Table.table>
          """
        end)

      doc = Floki.parse_fragment!(html)
      [row] = Floki.find(doc, "tr[data-placeholder]")
      assert Floki.attribute(row, "class") |> hd() =~ "lui-tr-placeholder"
      [cell] = Floki.find(row, "td")
      assert Floki.attribute(cell, "colspan") == ["2"]
      [button] = Floki.find(row, "button")
      assert Floki.attribute(button, "phx-click") == ["add"]
      assert Floki.attribute(button, "phx-window-keydown") == ["add"]
      assert Floki.attribute(button, "phx-key") == ["a"]
      assert Floki.attribute(button, "aria-keyshortcuts") == ["A"]
      assert Floki.attribute(button, "aria-label") == ["Add entity"]
      assert Floki.attribute(button, "disabled") == []
      assert Floki.attribute(button, "aria-disabled") == []
      assert Floki.text(button) =~ "Add entity"
      assert html =~ "lui-kbd"
      refute html =~ "lui-tr-selected"
    end

    test "table_head still renders a single header row" do
      html =
        render(fn assigns ->
          ~H"""
          <Table.table_head>
            <:col>Name</:col>
            <:col>Kind</:col>
          </Table.table_head>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert length(Floki.find(doc, "tr")) == 1
      refute html =~ "rowspan"
      refute html =~ "colspan"
    end
  end

  describe "tabs family" do
    test "active tab gets active class + aria-selected; patch tabs are links" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs id="t">
            <Tabs.tabs_list active_tab="all">
              <:tab name="all" patch="/orders?tab=all">All</:tab>
              <:tab name="pending" patch="/orders?tab=pending">Pending</:tab>
            </Tabs.tabs_list>
            <Tabs.tabs_panel name="all" active>CONTENT</Tabs.tabs_panel>
            <Tabs.tabs_panel name="pending" active={false}>HIDDEN</Tabs.tabs_panel>
          </Tabs.tabs>
          """
        end)

      assert html =~ ~s(role="tablist")
      assert html =~ "lui-tab-active"
      assert html =~ ~s(aria-selected="true")
      assert html =~ ~s(href="/orders?tab=all")
      assert html =~ "CONTENT"
      refute html =~ "HIDDEN"
    end

    test "click tabs render buttons with phx-value-tab defaulting to name" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list active_tab="a">
            <:tab name="b" phx-click="set_tab">B</:tab>
          </Tabs.tabs_list>
          """
        end)

      assert html =~ "<button"
      assert html =~ ~s(phx-click="set_tab")
      assert html =~ ~s(phx-value-tab="b")
    end

    test "segmented list with id mounts the tabs hook and can be a radiogroup" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list
            id="scope"
            variant="segmented"
            size="sm"
            active_tab="active"
            role="radiogroup"
            aria-label="View"
          >
            <:tab name="all" patch="/t">All</:tab>
            <:tab name="active" patch="/t?scope=active">Active</:tab>
            <:tab name="backlog" phx-click="set_scope">Backlog</:tab>
          </Tabs.tabs_list>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert Floki.attribute(Floki.find(doc, ".lui-segmented"), "role") == ["radiogroup"]
      assert html =~ ~s(phx-hook="LanternTabs")
      items = Floki.find(doc, "[data-part=segment]")
      assert length(items) == 3
      assert Floki.attribute(Enum.at(items, 1), "aria-checked") == ["true"]
      assert Floki.attribute(Enum.at(items, 1), "class") |> hd() =~ "lui-segmented-item-active"
      assert Floki.attribute(Enum.at(items, 1), "tabindex") == ["0"]
      assert Floki.attribute(Enum.at(items, 0), "tabindex") == ["-1"]
    end

    test "segmented list accepts large control-token sizing" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list id="scope-lg" variant="segmented" size="lg" active_tab="one" aria-label="Range">
            <:tab name="one">One</:tab>
            <:tab name="two">Two</:tab>
          </Tabs.tabs_list>
          """
        end)

      assert html =~ ~s(data-size="lg")
      assert html =~ ~s(aria-label="Range")
      assert html =~ ~s(aria-selected="true")
    end
  end

  describe "pagination/1" do
    defp patch_fn, do: fn params -> "/orders?" <> URI.encode_query(params) end

    test "renders pager window with current page and gaps" do
      html =
        render(
          fn assigns ->
            ~H"""
            <Pagination.pagination
              id="pg"
              meta={%{current_page: 5, total_pages: 20, page_size: 25, total_count: 500}}
              patch_fn={@pf}
            />
            """
          end,
          %{pf: patch_fn()}
        )

      assert html =~ "500 results"
      assert html =~ ~s(aria-current="page")
      assert html =~ "lui-pg-current"
      assert html =~ "lui-pg-gap"
      assert html =~ "/orders?page=6"
      assert html =~ "/orders?page=4"
      assert html =~ "25 / page"
      # page-size options patch back to page 1
      assert html =~ "page_size=50"
      assert html =~ ~s(data-selected)
    end

    test "prev disabled on first page, next disabled on last" do
      html =
        render(
          fn assigns ->
            ~H"""
            <Pagination.pagination id="pg" meta={%{current_page: 1, total_pages: 1}} patch_fn={@pf} />
            """
          end,
          %{pf: patch_fn()}
        )

      assert html =~ "lui-pg-disabled"
    end

    test "window/3 builds correct sequences" do
      assert Pagination.window(1, 1, 1) == [1]
      assert Pagination.window(1, 5, 1) == [1, 2, :gap, 5]
      assert Pagination.window(5, 20, 1) == [1, :gap, 4, 5, 6, :gap, 20]
      assert Pagination.window(20, 20, 1) == [1, :gap, 19, 20]
      assert Pagination.window(2, 3, 1) == [1, 2, 3]
    end
  end
end
