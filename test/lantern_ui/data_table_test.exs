defmodule LanternUI.DataTableTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.DataTable

  @meta %{
    flop: %{page_size: 25, order_by: [:name], order_directions: [:asc]},
    params: %{"filters" => %{"0" => %{"field" => "status", "value" => "active"}}},
    current_page: 2,
    total_pages: 4,
    page_size: 25,
    total_count: 100
  }

  defp render(fun, assigns) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  defp rows, do: [%{id: 1, name: "Ada"}, %{id: 2, name: "Alan"}]

  defp table(assigns) do
    ~H"""
    <DataTable.data_table
      id="t"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      title="Orders"
    >
      <:col :let={r} label="Name" field={:name} sortable>{r.name}</:col>
      <:col :let={r} label="ID">{r.id}</:col>
      <:bulk_action label="Delete" icon="trash" event="bulk-delete" color="danger" />
      <:row_action :let={r}>ACT-{r.id}</:row_action>
      <:empty>NOTHING</:empty>
    </DataTable.data_table>
    """
  end

  test "pagination={false} drops the pagination bar, keeping the rows" do
    html =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table id="t" rows={@rows} meta={@meta} path="/orders" pagination={false}>
            <:col :let={r} label="Name">{r.name}</:col>
          </DataTable.data_table>
          """
        end,
        %{rows: rows(), meta: @meta}
      )

    assert html =~ "Ada"
    refute html =~ "t-pagination"

    assert render(&table/1, %{rows: rows(), meta: @meta, selected: MapSet.new()}) =~
             "t-pagination"
  end

  test "current_id marks that one row as current, apart from the selection" do
    html =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table id="t" rows={@rows} meta={@meta} path="/orders" current_id="2">
            <:col :let={r} label="Name">{r.name}</:col>
          </DataTable.data_table>
          """
        end,
        %{rows: rows(), meta: @meta}
      )

    [current] = Regex.scan(~r/<tr[^>]*aria-current="true"[^>]*>/, html)
    assert hd(current) =~ "lui-row-current"
    refute hd(current) =~ "lui-tr-selected"
    assert [_] = Regex.scan(~r/lui-row-current/, html)
  end

  test "renders title, sortable header, rows, row actions, pagination" do
    html = render(&table/1, %{rows: rows(), meta: @meta, selected: MapSet.new()})

    assert html =~ "Orders"
    # sortable header toggles :name asc -> desc, keeps filters, drops page
    assert html =~ "order_directions[]=desc"
    assert html =~ "filters[0][field]=status"
    refute html =~ ~r/lui-th-sort[^>]*href="[^"]*page=/
    # sort indicator on the active column
    assert html =~ "↑"
    assert html =~ "Ada"
    assert html =~ "ACT-1"
    # pagination present with meta paging
    assert html =~ "100 results"
    assert html =~ "page=3"
  end

  # ── aria-sort contract ────────────────────────────────────────────────────
  # ARIA puts the sort state on the header *cell*, not on the inner control, and
  # only on columns that actually sort. The glyph alone told a sighted user which
  # column was sorted and told a screen-reader user nothing.

  defp sorted_table(assigns) do
    ~H"""
    <DataTable.data_table
      id="s"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      show_checkboxes={false}
    >
      <:col :let={r} label="Name" field={:name} sortable>{r.name}</:col>
      <:col :let={r} label="ID" field={:id} sortable>{r.id}</:col>
      <:col :let={r} label="Plain">{r.name}</:col>
    </DataTable.data_table>
    """
  end

  defp header_aria_sorts(meta) do
    render(&sorted_table/1, %{rows: rows(), meta: meta, selected: MapSet.new()})
    |> Floki.parse_fragment!()
    |> Floki.find("th.lui-th")
    |> Enum.map(&(Floki.attribute(&1, "aria-sort") |> List.first()))
  end

  defp meta_ordered(dirs) do
    %{@meta | flop: %{page_size: 25, order_by: [:name], order_directions: dirs}}
  end

  test "sortable headers expose aria-sort; plain headers expose none at all" do
    # Name is the active asc sort, ID is sortable but inactive, Plain is not sortable.
    assert header_aria_sorts(meta_ordered([:asc])) == ["ascending", "none", nil]
    assert header_aria_sorts(meta_ordered([:desc])) == ["descending", "none", nil]
  end

  test "aria-sort lives on the th, never on the inner sort link" do
    html = render(&sorted_table/1, %{rows: rows(), meta: @meta, selected: MapSet.new()})
    doc = Floki.parse_fragment!(html)

    assert Floki.find(doc, "a.lui-th-sort[aria-sort]") == []
    assert Floki.find(doc, "th[aria-sort]") != []
  end

  test "sort_direction/2 is the single source the glyph indicator derives from" do
    assert DataTable.sort_direction(meta_ordered([:asc]), :name) == "ascending"
    assert DataTable.sort_direction(meta_ordered([:desc]), :name) == "descending"
    assert DataTable.sort_direction(meta_ordered([:asc]), :id) == "none"

    assert DataTable.sort_indicator(meta_ordered([:asc]), :name) == "↑"
    assert DataTable.sort_indicator(meta_ordered([:desc]), :name) == "↓"
    assert DataTable.sort_indicator(meta_ordered([:asc]), :id) == ""
  end

  test "fill mode adds lui-datatable-fill; default does not" do
    off = render(&table/1, %{rows: rows(), meta: @meta, selected: MapSet.new()})
    refute off =~ "lui-datatable-fill"

    on =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table id="t" fill rows={@rows} meta={@meta} path="/o" selected_ids={@selected}>
            <:col :let={r} label="Name">{r.name}</:col>
          </DataTable.data_table>
          """
        end,
        %{rows: rows(), meta: @meta, selected: MapSet.new()}
      )

    assert on =~ "lui-datatable-fill"
  end

  test "the table wrap contains absolutely placed cell content" do
    css = File.read!("priv/static/lantern_ui.css")

    # An sr-only cell label is position:absolute; an unpositioned scroller does not
    # clip it, so a sideways-scrolling table widened the whole page on a phone.
    assert css =~ ~r/\.lui-table-wrap \{ container-type: inline-size; position: relative; \}/
  end

  test "the compact app bar clips its breadcrumb instead of running under the actions" do
    css = File.read!("priv/static/lantern_ui.css")

    assert css =~
             ~r/\.lui-app\[data-compact\] \.lui-appbar-header \.lui-breadcrumb \{ overflow: hidden; \}/

    assert css =~
             ~r/@media \(max-width: 40rem\) \{\n  \.lui-app\[data-compact\] \.lui-appbar-header \.lui-breadcrumb-item:not\(:last-child\)/
  end

  test "fill CSS scrolls list and cards, not only the table wrap" do
    css = File.read!("priv/static/lantern_ui.css")

    # All three row surfaces share the remaining-height + internal-scroll contract.
    assert css =~ ~r/\.lui-datatable-fill > \.lui-table-wrap,/
    assert css =~ ~r/\.lui-datatable-fill > \.lui-dt-list,/
    assert css =~ ~r/\.lui-datatable-fill > \.lui-dt-cards \{/

    # Pagination and chrome must not shrink when the rows area claims remaining height.
    assert css =~ ~r/\.lui-datatable-fill > \.lui-dt-pagination \{/

    # Nested fill tables (page_layout wrapping the table) still drop the 4rem
    # main gutter; a child combinator would miss them.
    assert css =~ ~r/\.lui-app-main:has\(\.lui-datatable-fill\) \{ padding-bottom: 1\.5rem; \}/
    refute css =~ ~r/\.lui-app-main:has\(> \.lui-datatable-fill\)/
  end

  test "selection: checkboxes, selected row class, bulk bar + events" do
    html = render(&table/1, %{rows: rows(), meta: @meta, selected: MapSet.new([1])})

    assert html =~ ~s(phx-click="toggle_select")
    assert html =~ ~s(phx-value-id="1")
    assert html =~ ~s(phx-click="select_all_page")
    assert html =~ "lui-tr-selected"
    assert html =~ "1 selected"
    assert html =~ ~s(phx-click="bulk-delete")
    assert html =~ ~s(phx-click="clear_selection")
    assert html =~ "data-indeterminate"

    all = MapSet.new(rows(), & &1.id)
    refute render(&table/1, %{rows: rows(), meta: @meta, selected: all}) =~ "data-indeterminate"
  end

  test "no bulk bar when nothing selected" do
    html = render(&table/1, %{rows: rows(), meta: @meta, selected: MapSet.new()})
    refute html =~ "lui-dt-bulkbar"
    refute html =~ "data-indeterminate"
  end

  test "empty slot renders outside the scrolling table wrap" do
    html = render(&table/1, %{rows: [], meta: @meta, selected: MapSet.new()})
    doc = Floki.parse_fragment!(html)
    assert doc |> Floki.find(".lui-dt-empty") |> Floki.text() =~ "NOTHING"
    refute doc |> Floki.find(".lui-table-wrap") |> Floki.text() =~ "NOTHING"
  end

  test "placeholder row spans checkbox, columns, and row actions" do
    html =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table id="t" rows={@rows} meta={@meta} path="/orders">
            <:col :let={r} label="Name">{r.name}</:col>
            <:col :let={r} label="ID">{r.id}</:col>
            <:row_action :let={r}>ACT-{r.id}</:row_action>
            <:placeholder label="Add order" kbd="A" event="add_order" />
          </DataTable.data_table>
          """
        end,
        %{rows: rows(), meta: @meta}
      )

    doc = Floki.parse_fragment!(html)
    [cell] = Floki.find(doc, "tr[data-placeholder] td")
    assert Floki.attribute(cell, "colspan") == ["4"]
    [button] = Floki.find(doc, "tr[data-placeholder] button")
    assert Floki.attribute(button, "phx-click") == ["add_order"]
    assert Floki.attribute(button, "phx-window-keydown") == ["add_order"]
    assert Floki.attribute(button, "phx-key") == ["a"]
    assert Floki.attribute(button, "disabled") == []
    assert Floki.attribute(button, "aria-disabled") == []
    assert html =~ "Ada"
    assert html =~ "Add order"
  end

  test "placeholder without an empty slot is the empty-add intent" do
    html =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table id="t" rows={[]} meta={@meta} path="/orders" show_checkboxes={false}>
            <:col :let={r} label="Name">{r.name}</:col>
            <:placeholder label="Add order" event="add_order" />
          </DataTable.data_table>
          """
        end,
        %{meta: @meta}
      )

    refute html =~ "Nothing here yet"
    refute html =~ "lui-dt-empty"
    assert html =~ "lui-tr-placeholder"
    assert html =~ "Add order"
  end

  test "sort_path toggles and resets direction" do
    assert DataTable.sort_path("/x", @meta, :name) =~ "order_directions[]=desc"
    assert DataTable.sort_path("/x", @meta, :other) =~ "order_directions[]=asc"
    assert DataTable.sort_path("/x", @meta, :other) =~ "order_by[]=other"
  end

  test "page_path preserves filters and page_size" do
    path = DataTable.page_path("/x", @meta, %{page: 3})
    assert path =~ "page=3"
    assert path =~ "page_size=25"
    assert path =~ "filters[0][value]=active"
  end

  defp stat_table(assigns) do
    ~H"""
    <DataTable.data_table id="s" rows={@rows} meta={@meta} path="/orders" selected_ids={@selected}>
      <:stat label="Total" value="42" icon="hero-check-circle" subtitle="Last 24 hours" />
      <:stat label="Linked" href="/orders/linked" class="custom-stat">{@linked_value}</:stat>
      <:col :let={r} label="Name">{r.name}</:col>
    </DataTable.data_table>
    """
  end

  test "stat slot preserves its appearance classes, attributes, and inner content" do
    html =
      render(&stat_table/1, %{
        rows: rows(),
        meta: @meta,
        selected: MapSet.new(),
        linked_value: "custom value"
      })

    doc = Floki.parse_fragment!(html)

    assert Floki.attribute(Floki.find(doc, ".lui-dt-overview-body"), "data-part") == [
             "collapse-body"
           ]

    assert Floki.attribute(Floki.find(doc, ".lui-dt-stats"), "class") == ["lui-dt-stats"]
    assert html =~ "lui-dt-stat-static"
    assert html =~ "custom-stat"
    assert html =~ "42"
    assert html =~ "Last 24 hours"
    assert html =~ "custom value"
    assert html =~ "/orders/linked"
  end

  test "meta without flop/params still works (plain maps)" do
    meta = %{current_page: 1, total_pages: 1, page_size: nil, total_count: 0}

    html =
      render(&table/1, %{rows: [], meta: meta, selected: MapSet.new()})

    assert html =~ "lui-datatable"
    assert DataTable.sort_path("/x", meta, :name) =~ "order_by[]=name"
  end

  # Frozen baseline for the no-:list_item path. Captured from the pre-list-view
  # markup so additive list work cannot change default table rendering.
  @baseline_meta %{
    flop: %{page_size: 25, order_by: [:name], order_directions: [:asc]},
    params: %{},
    current_page: 1,
    total_pages: 1,
    page_size: 25,
    total_count: 2
  }

  defp baseline_table(assigns) do
    ~H"""
    <DataTable.data_table
      id="baseline"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      show_checkboxes={false}
    >
      <:col :let={r} label="Name" field={:name} sortable>{r.name}</:col>
      <:col :let={r} label="ID">{r.id}</:col>
      <:row_action :let={r}>ACT-{r.id}</:row_action>
    </DataTable.data_table>
    """
  end

  # Whitespace-normalized freeze of the default table body. Captured from the
  # pre-list-view path; any change to headers/rows/actions without :list_item
  # fails this test.
  @baseline_table_html """
  <table class="lui-table"><thead class="lui-thead"><tr><th class="lui-th" scope="col" aria-sort="ascending"><a href="/orders?order_by[]=name&amp;order_directions[]=desc" data-phx-link="patch" data-phx-link-state="push" class="lui-th-sort">Name<span class="lui-th-sort-icon">↑</span></a></th><th class="lui-th" scope="col"><span>ID</span></th><th class="lui-th lui-th-actions" scope="col"></th></tr></thead><tbody class="lui-tbody"><tr class="lui-tr"><td class="lui-td">Ada</td><td class="lui-td">1</td><td class="lui-td lui-td-actions">ACT-1</td></tr><tr class="lui-tr"><td class="lui-td">Alan</td><td class="lui-td">2</td><td class="lui-td lui-td-actions">ACT-2</td></tr></tbody></table>
  """

  defp squash_html(html) do
    html
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r" (?=<)", "")
    |> String.replace(~r"(?<=>) ", "")
    |> String.trim()
  end

  test "without :list_item the table path is unchanged (baseline freeze)" do
    html =
      render(&baseline_table/1, %{
        rows: rows(),
        meta: @baseline_meta,
        selected: MapSet.new()
      })

    # No list chrome or list body
    refute html =~ "lui-dt-list"
    refute html =~ "List view"
    refute html =~ "view=list"
    refute html =~ "lui-dt-viewtoggle"

    # Classic table chrome only
    assert html =~ ~s(class="lui-table-wrap")
    assert html =~ ~s(class="lui-thead")
    assert html =~ ~s(class="lui-tbody")
    assert html =~ "Ada"
    assert html =~ "ACT-1"
    assert html =~ "ACT-2"

    # Byte-identical freeze of the table markup (whitespace-normalized so HEEx
    # indentation noise does not mask real structure changes).
    [_, table_inner] = Regex.run(~r/<table class="lui-table">(.*?)<\/table>/s, html)

    table =
      table_inner
      |> String.replace(~r/ data-column-key="[^"]+"/, "")
      |> String.replace(~r/ data-column-label="[^"]+"/, "")
      |> then(&squash_html(~s(<table class="lui-table">#{&1}</table>)))

    assert table == squash_html(@baseline_table_html)
  end

  defp list_only_table(assigns) do
    ~H"""
    <DataTable.data_table
      id="list-only"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      view={@view}
      show_checkboxes={false}
    >
      <:list_item :let={r}>
        <span class="name">{r.name}</span>
      </:list_item>
    </DataTable.data_table>
    """
  end

  defp list_table(assigns) do
    ~H"""
    <DataTable.data_table
      id="list"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      view={@view}
      search_field={:search}
    >
      <:col :let={r} label="Name">{r.name}</:col>
      <:list_item :let={r}>
        <span class="name">{r.name}</span>
      </:list_item>
      <:row_action :let={r}>
        <button type="button" phx-click="delete" phx-value-id={r.id}>Del-{r.id}</button>
      </:row_action>
      <:empty>NOTHING</:empty>
    </DataTable.data_table>
    """
  end

  test "view=list with :list_item renders lui-dt-list and no thead" do
    html =
      render(&list_table/1, %{
        rows: rows(),
        meta: @meta,
        selected: MapSet.new(),
        view: "list"
      })

    assert html =~ "lui-dt-list"
    refute html =~ "data-lantern-collapse-scope"
    assert html =~ "lui-dt-list-row"
    assert html =~ ~s(class="name")
    assert html =~ "Ada"
    assert html =~ "Alan"
    refute html =~ "lui-thead"
    refute html =~ "lui-table-wrap"
    refute html =~ "lui-dt-cards"
    # toolbar chrome still present in list view
    assert html =~ "lui-dt-search"
    assert html =~ "lui-dt-pagination"
  end

  test ":row_action content still renders in list view" do
    html =
      render(&list_table/1, %{
        rows: rows(),
        meta: @meta,
        selected: MapSet.new(),
        view: "list"
      })

    assert html =~ "lui-dt-list-actions"
    assert html =~ "Del-1"
    assert html =~ "Del-2"
    assert html =~ ~s(phx-click="delete")
    # actions sit in their own container, not nested under a row-level anchor
    refute html =~ ~r/lui-dt-list-row[^>]*>\s*<a/
  end

  defp cards_table(assigns) do
    ~H"""
    <DataTable.data_table
      id="cards"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      view="cards"
    >
      <:col :let={r} label="Name">{r.name}</:col>
      <:card :let={r}>CARD-{r.name}</:card>
      <:empty>NOTHING</:empty>
    </DataTable.data_table>
    """
  end

  defp tile_table(assigns) do
    ~H"""
    <DataTable.data_table
      id="tiles"
      rows={@rows}
      meta={@meta}
      path="/orders"
      selected_ids={@selected}
      show_checkboxes
      active_view={@view}
      column_settings={false}
      card_layout="tile"
      row_click={fn r -> Phoenix.LiveView.JS.push("open", value: %{id: r.id}) end}
    >
      <:col :let={r} label="Name">{r.name}</:col>
      <:card :let={r}>TILE-{r.name}</:card>
      <:row_action :let={r}><button>ACT-{r.id}</button></:row_action>
    </DataTable.data_table>
    """
  end

  test "column_settings false drops columns/density and inlines the layout switch" do
    html = render(&tile_table/1, %{rows: rows(), meta: @meta, selected: [1], view: "table"})

    assert html =~ ~s(id="tiles-layout")
    assert html =~ ~r/>\s*Grid\s*</
    refute html =~ ~s(id="tiles-display")
    refute html =~ "Column visibility"
    refute html =~ "lui-dt-density"
  end

  test "tile cards carry selection, the row click and overlaid actions" do
    html = render(&tile_table/1, %{rows: rows(), meta: @meta, selected: [1], view: "cards"})

    assert html =~ ~s(data-card-layout="tile")
    assert html =~ "TILE-Ada"
    assert html =~ "lui-dt-card-check"
    assert html =~ ~r/lui-dt-card-tile[^"]*lui-dt-card-selected/
    assert html =~ "data-row-click"
    assert html =~ "ACT-2"
  end

  test "cards empty uses the :empty slot, matching list and table" do
    empty = %{@meta | current_page: 1, total_pages: 0, total_count: 0}

    cards =
      render(&cards_table/1, %{rows: [], meta: empty, selected: MapSet.new()})

    assert cards =~ "NOTHING"
    refute cards =~ "Nothing here yet"

    list =
      render(&list_table/1, %{
        rows: [],
        meta: empty,
        selected: MapSet.new(),
        view: "list"
      })

    assert list =~ "NOTHING"
    refute list =~ "Nothing here yet"
  end

  test "list toggle is absent when no :list_item is given" do
    html = render(&table/1, %{rows: rows(), meta: @meta, selected: MapSet.new()})
    refute html =~ "List view"
    refute html =~ "view=list"
    refute html =~ "lui-dt-viewtoggle"
  end

  test "list toggle appears only when :list_item is given" do
    html =
      render(&list_table/1, %{
        rows: rows(),
        meta: @meta,
        selected: MapSet.new(),
        view: "table"
      })

    assert html =~ ~s(id="list-display")
    assert html =~ "List"
    assert html =~ "view=list"
    # Grid is absent without :card.
    refute html =~ "Grid"
  end

  test "list-only with no :col renders list and no viewtoggle" do
    html =
      render(&list_only_table/1, %{
        rows: rows(),
        meta: @meta,
        selected: MapSet.new(),
        view: "list"
      })

    assert html =~ "lui-dt-list"
    assert html =~ "Ada"
    refute html =~ "lui-dt-viewtoggle"
    refute html =~ "lui-thead"
    refute html =~ "lui-table-wrap"
  end

  test "list-only coerces view=table to list when there is no :col" do
    html =
      render(&list_only_table/1, %{
        rows: rows(),
        meta: @meta,
        selected: MapSet.new(),
        view: "table"
      })

    assert html =~ "lui-dt-list"
    refute html =~ "lui-table-wrap"
    refute html =~ "lui-dt-viewtoggle"
  end

  test "views=[list] hides the toggle even when :col is present" do
    html =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table
            id="pinned-list"
            rows={@rows}
            meta={@meta}
            path="/orders"
            selected_ids={@selected}
            view="list"
            views={["list"]}
            show_checkboxes={false}
          >
            <:col :let={r} label="Name">{r.name}</:col>
            <:list_item :let={r}>{r.name}</:list_item>
          </DataTable.data_table>
          """
        end,
        %{rows: rows(), meta: @meta, selected: MapSet.new()}
      )

    assert html =~ "lui-dt-list"
    refute html =~ "lui-dt-viewtoggle"
    refute html =~ "lui-table-wrap"
  end

  test "exactly one view renders at a time" do
    base = %{rows: rows(), meta: @meta, selected: MapSet.new()}

    list_html = render(&list_table/1, Map.put(base, :view, "list"))
    assert list_html =~ "lui-dt-list"
    refute list_html =~ "lui-table-wrap"
    refute list_html =~ "lui-dt-cards"

    table_html = render(&list_table/1, Map.put(base, :view, "table"))
    assert table_html =~ "lui-table-wrap"
    refute table_html =~ "lui-dt-list"
    refute table_html =~ "lui-dt-cards"

    both =
      render(
        fn assigns ->
          ~H"""
          <DataTable.data_table
            id="both"
            rows={@rows}
            meta={@meta}
            path="/orders"
            selected_ids={@selected}
            view={@view}
          >
            <:col :let={r} label="Name">{r.name}</:col>
            <:card :let={r}>CARD-{r.name}</:card>
            <:list_item :let={r}>LIST-{r.name}</:list_item>
          </DataTable.data_table>
          """
        end,
        Map.put(base, :view, "cards")
      )

    assert both =~ "CARD-Ada"
    assert both =~ "lui-dt-cards"
    refute both =~ "lui-dt-list"
    refute both =~ "lui-table-wrap"
    refute both =~ "LIST-Ada"
  end

  describe "flush and the pagination bar" do
    defp plain_table(assigns) do
      ~H"""
      <DataTable.data_table
        id="t"
        rows={@rows}
        meta={@meta}
        path="/orders"
        selected_ids={@selected}
        flush={@flush}
      >
        <:col :let={r} label="Name">{r.name}</:col>
        <:empty>NOTHING</:empty>
      </DataTable.data_table>
      """
    end

    test "flush marks the root so the panel chrome can be dropped" do
      base = %{rows: rows(), meta: @meta, selected: MapSet.new()}

      refute render(&plain_table/1, Map.put(base, :flush, false)) =~ "lui-datatable-flush"
      assert render(&plain_table/1, Map.put(base, :flush, true)) =~ "lui-datatable-flush"
    end

    test "the bar shows on a single page, because it carries the result count" do
      single = %{@meta | current_page: 1, total_pages: 1, total_count: 6}

      html =
        render(&plain_table/1, %{rows: rows(), meta: single, selected: MapSet.new(), flush: false})

      assert html =~ "lui-dt-pagination"
      assert html =~ "6 results"
    end

    test "an empty table has no count to report, so it has no bar" do
      empty = %{@meta | current_page: 1, total_pages: 0, total_count: 0}

      html =
        render(&plain_table/1, %{rows: [], meta: empty, selected: MapSet.new(), flush: false})

      assert html =~ "NOTHING"
      refute html =~ "lui-dt-pagination"
    end
  end

  describe "filter preset tabs" do
    defp tabbed(assigns) do
      ~H"""
      <DataTable.data_table
        id="t"
        rows={@rows}
        meta={@meta}
        path="/orders"
        selected_ids={MapSet.new()}
        search_field={:search}
      >
        <:tab label="All" />
        <:tab label="Active" filters={[%{field: "status", value: "active"}]} />
        <:col :let={r} label="Name">{r.name}</:col>
      </DataTable.data_table>
      """
    end

    defp meta_with(filters), do: %{@meta | params: %{"filters" => filters}}

    # The label of whichever tab is marked selected.
    defp selected_tab(html) do
      Regex.scan(~r/aria-selected="(true|false)">\s*(\w+)/, html)
      |> Enum.find_value(fn [_, sel, label] -> sel == "true" && label end)
    end

    test "the tab matching the current filters is the active one" do
      filtered = meta_with(%{"0" => %{"field" => "status", "value" => "active"}})

      assert render(&tabbed/1, %{rows: rows(), meta: filtered}) |> selected_tab() == "Active"
      assert render(&tabbed/1, %{rows: rows(), meta: meta_with(%{})}) |> selected_tab() == "All"
    end

    test "an open search survives a tab click, and does not stop a tab matching" do
      searching =
        meta_with(%{
          "0" => %{"field" => "status", "value" => "active"},
          "1" => %{"field" => "search", "value" => "ada"}
        })

      html = render(&tabbed/1, %{rows: rows(), meta: searching})

      # the search is not a slice, so it does not disqualify the Active tab
      assert selected_tab(html) == "Active"

      # and every tab link carries it forward, the unfiltered one included
      assert html =~ ~s(href="/orders?filters[0][field]=search&amp;filters[0][value]=ada")

      assert html =~
               ~s(href="/orders?filters[0][field]=status&amp;filters[0][value]=active) <>
                 ~s(&amp;filters[1][field]=search&amp;filters[1][value]=ada")
    end
  end

  defp cards_actions_table(assigns) do
    ~H"""
    <DataTable.data_table id="cards" rows={@rows} meta={@meta} path="/orders" view="cards">
      <:col :let={r} label="Name" hide_below="md">{r.name}</:col>
      <:card :let={r}>CARD-{r.name}</:card>
      <:row_action :let={r}>ACT-{r.id}</:row_action>
    </DataTable.data_table>
    """
  end

  test ":row_action renders on each card, beside the card content" do
    html = render(&cards_actions_table/1, %{rows: rows(), meta: @meta})
    cards = html |> Floki.parse_fragment!() |> Floki.find(".lui-dt-card")
    assert length(cards) == 2
    assert Floki.find(cards, ".lui-dt-card-main") |> Floki.text() =~ "CARD-Ada"
    assert Floki.find(cards, ".lui-dt-card-actions") |> Floki.text() =~ "ACT-1"
  end

  test "hide_below marks the column's header and body cells" do
    html = render(&hide_table/1, %{rows: rows(), meta: @meta})
    doc = Floki.parse_fragment!(html)
    assert doc |> Floki.find(~s(th[data-hide-below="md"])) |> length() == 1
    assert doc |> Floki.find(~s(td[data-hide-below="md"])) |> length() == 2
    assert doc |> Floki.find("[data-hide-below]") |> length() == 3
  end

  defp hide_table(assigns) do
    ~H"""
    <DataTable.data_table id="t" rows={@rows} meta={@meta} path="/orders">
      <:col :let={r} label="Name">{r.name}</:col>
      <:col :let={r} label="ID" hide_below="md">{r.id}</:col>
    </DataTable.data_table>
    """
  end

  defp row_menu_fixture(assigns) do
    ~H"""
    <DataTable.row_menu id="m1"><button>Edit</button></DataTable.row_menu>
    """
  end

  test "row_menu trigger has an accessible name and the 40px target class" do
    html = render(&row_menu_fixture/1, %{})
    [trigger] = html |> Floki.parse_fragment!() |> Floki.find("button.lui-row-menu-trigger")
    assert Floki.attribute(trigger, "aria-label") == ["Row actions"]
  end
end
