defmodule LanternUI.DataTableTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.DataTable
  import Phoenix.LiveViewTest

  alias LanternUI.Components.DataTable
  alias Phoenix.LiveView.{Diff, JS, Socket}

  defmodule Meta do
    # The shape of `Flop.Meta`: a struct, which has no `meta[:key]`.
    defstruct [:flop, :params, :current_page, :total_pages, :page_size, :total_count]
  end

  @rows [%{id: 1, name: "Ada", age: 36}, %{id: 2, name: "Alan", age: 41}]

  defp meta(params \\ %{}, more \\ %{}) do
    Map.merge(
      %{
        flop: %{page_size: 25, order_by: [:name], order_directions: [:asc]},
        params: params,
        current_page: 2,
        total_pages: 4,
        page_size: 25,
        total_count: 100
      },
      more
    )
  end

  defp by(filters) do
    %{"filters" => Map.new(Enum.with_index(filters), fn {f, i} -> {to_string(i), f} end)}
  end

  defp filter(field, value, op \\ nil) do
    filter = %{"field" => field, "value" => value}
    if op, do: Map.put(filter, "op", op), else: filter
  end

  # Slots as the compiler builds them, so a test names only what it is about.
  defp entry(name, attrs \\ [], fun \\ fn _ -> nil end),
    do: Map.merge(%{__slot__: name, inner_block: fn _, row -> fun.(row) end}, Map.new(attrs))

  defp name_col(attrs \\ []),
    do:
      entry(:col, Keyword.merge([label: "Name", field: :name, sortable: true], attrs), & &1.name)

  defp age_col(attrs \\ []),
    do: entry(:col, [label: "Age", field: :age, sortable: true, numeric: true] ++ attrs, & &1.age)

  defp html(attrs) do
    defaults = %{
      id: "t",
      rows: @rows,
      meta: meta(),
      path: "/people",
      col: [name_col(), age_col()]
    }

    render_component(&data_table/1, Map.merge(defaults, Map.new(attrs)))
  end

  defp doc(attrs \\ []), do: attrs |> html() |> Floki.parse_document!()

  defp text(doc, selector),
    do: doc |> Floki.find(selector) |> Enum.map(&(&1 |> Floki.text(sep: " ") |> squish()))

  defp squish(text), do: text |> String.split() |> Enum.join(" ")

  # The path of an icon, which tells it from the others.
  defp icon(name) do
    [path] =
      Regex.run(~r/ d="[^"]+"/, render_component(&LanternUI.Components.Icon.icon/1, name: name))

    path
  end

  defp query(url),
    do: url |> URI.parse() |> Map.get(:query) |> to_string() |> Plug.Conn.Query.decode()

  defp href(doc, selector) do
    assert [url] = Floki.attribute(doc, selector, "href")
    query(url)
  end

  describe "the table" do
    test "shows a header for each column and a cell for each value" do
      doc =
        doc(
          title: "People",
          description: "All of them",
          header_action: [entry(:header_action, [], fn _ -> "Invite" end)]
        )

      assert text(doc, "h2") == ["People"]
      assert text(doc, ".lui-dt-header p") == ["All of them"]
      assert text(doc, ".lui-dt-header-actions") == ["Invite"]
      assert text(doc, "th") == ["Name ↑", "Age ↕\uFE0E"]
      assert text(doc, "tbody tr") == ["Ada 36", "Alan 41"]

      assert text(doc, "td.lui-td-num") == ["36", "41"]
    end

    test "is only the rows when it is given nothing else" do
      doc = doc(pagination: false)
      assert [{"div", _, [{"div", _, [{"table", _, _}]}]}] = doc
      assert Floki.find(doc, "input") == []
    end

    test "class, flush, fill, density and other attributes reach the element" do
      doc =
        doc(class: "mine", flush: true, fill: true, density: "compact", rest: %{"data-x": "1"})

      assert Floki.attribute(doc, "#t", "class") == [
               "lui-datatable lui-datatable-fill lui-datatable-flush mine"
             ]

      assert Floki.attribute(doc, "#t", "data-density") == ["compact"]
      assert Floki.attribute(doc, "#t", "data-x") == ["1"]
      assert Floki.attribute(doc(), "#t", "class") == ["lui-datatable"]
    end

    test "a column has its own classes and a width to disappear at" do
      doc = doc(col: [name_col(class: "head", td_class: "cell", hide_below: "md")])

      assert Floki.attribute(doc, "th", "class") == ["lui-th head"]
      assert Floki.attribute(doc, "td", "class") == ["lui-td cell", "lui-td cell"]
      assert Floki.attribute(doc, "[data-hide-below=md]", "class") |> length() == 3
    end

    test "every column has a name for screen readers, also those without a title" do
      doc =
        doc(
          show_checkboxes: true,
          row_toggle: fn _ -> JS.push("open") end,
          row_action: [entry(:row_action, [], &"menu #{&1.id}")]
        )

      assert ["Details", "", "Name ↑", "Age ↕\uFE0E", "Actions"] = text(doc, "th")
      assert Floki.attribute(doc, "th input", "aria-label") == ["Select all on page"]
      assert text(doc, "td.lui-td-actions") == ["menu 1", "menu 2"]
    end

    test "works with a struct as meta, and with a map that has almost nothing" do
      struct = struct!(Meta, meta())

      assert text(doc(meta: struct, search_field: :name), ".lui-pagination-count") == [
               "100 results"
             ]

      assert text(doc(meta: %{current_page: 1, total_pages: 1}), "tbody tr") == [
               "Ada 36",
               "Alan 41"
             ]
    end
  end

  describe "empty" do
    test "says so under the header and leaves out the pages" do
      for view <- ["table", "list", "cards"] do
        layout = [
          active_view: view,
          list_item: (view == "list" && [entry(:list_item)]) || [],
          card: (view == "cards" && [entry(:card)]) || []
        ]

        doc = doc([rows: []] ++ layout)
        assert text(doc, ".lui-dt-empty") == ["Nothing here yet"]
        assert Floki.find(doc, ".lui-pagination") == []

        doc = doc([rows: [], empty: [entry(:empty, [], fn _ -> "No people" end)]] ++ layout)
        assert text(doc, "#t > .lui-dt-empty") == ["No people"]
      end

      assert Floki.find(doc(), ".lui-dt-empty") == []
    end

    test "nil is no rows" do
      assert text(doc(rows: nil), ".lui-dt-empty") == ["Nothing here yet"]
    end

    test "a placeholder row is enough to say what to do" do
      doc = doc(rows: [], placeholder: [entry(:placeholder, label: "Add person", event: "add")])
      assert Floki.find(doc, ".lui-dt-empty") == []
      assert text(doc, "tr.lui-tr-placeholder") == ["Add person"]
    end
  end

  test "a placeholder row spans every column and passes on its event, link and icon" do
    doc =
      doc(
        show_checkboxes: true,
        target: "#here",
        row_action: [entry(:row_action)],
        placeholder: [
          entry(:placeholder, label: "Add", event: "add", kbd: "A"),
          entry(:placeholder, label: "Import", navigate: "/import", icon: "arrow-path")
        ]
      )

    assert Floki.attribute(doc, ".lui-tr-placeholder td", "colspan") == ["4", "4"]
    assert Floki.attribute(doc, ".lui-tr-placeholder button", "phx-click") == ["add"]
    assert Floki.attribute(doc, ".lui-tr-placeholder button", "phx-target") == ["#here"]
    assert Floki.attribute(doc, ".lui-tr-placeholder a", "href") == ["/import"]
  end

  describe "sorting" do
    test "the header says the direction, and its link turns it around" do
      for {direction, name, arrow, next} <- [
            {:asc, "ascending", "↑", "desc"},
            {:desc, "descending", "↓", "asc"}
          ] do
        flop = %{page_size: 25, order_by: [:name], order_directions: [direction]}
        doc = doc(meta: meta(by([filter("age", "36")]), %{flop: flop}))

        assert Floki.attribute(doc, "th", "aria-sort") == [name, "none"]
        assert text(doc, "th:first-child [aria-hidden=true]") == [arrow]

        assert %{
                 "order_by" => ["name"],
                 "order_directions" => [^next],
                 "filters" => %{"0" => %{"field" => "age"}}
               } =
                 query = href(doc, "th:first-child a")

        refute query["page"]

        assert %{"order_by" => ["age"], "order_directions" => ["asc"]} =
                 href(doc, "th:last-child a")
      end
    end

    test "the query wins over the default order of flop" do
      doc = doc(meta: meta(%{"order_by" => ["age"], "order_directions" => ["desc_nulls_last"]}))
      assert Floki.attribute(doc, "th", "aria-sort") == ["none", "descending"]
    end

    test "a column needs both a field and sortable" do
      doc = doc(col: [name_col(sortable: false), name_col(field: nil)])
      assert Floki.attribute(doc, "th", "aria-sort") == []
      assert Floki.find(doc, "th a") == []
    end

    test "cards and lists have no headers, so they get a select" do
      cards = [
        active_view: "cards",
        card: [entry(:card, [], & &1.name)],
        meta: meta(%{"page" => "3"})
      ]

      doc = doc(cards)

      assert Floki.attribute(doc, "label", "for") == ["t-sort"]
      assert text(doc, "select#t-sort option") == ["Name", "Age"]
      assert Floki.attribute(doc, "#t-sort option[selected]", "value") == ["name"]
      [_name, path] = Floki.attribute(doc, "#t-sort option", "data-sort-path")

      assert query(path) == %{
               "order_by" => ["age"],
               "order_directions" => ["asc"],
               "view" => "cards"
             }

      assert %{"order_directions" => ["desc"]} = href(doc, "a[aria-label='Sort descending']")

      unsorted = doc(cards ++ [meta: meta(%{}, %{flop: %{}})])
      assert text(unsorted, "#t-sort option[selected]") == ["Choose field"]
      assert Floki.find(unsorted, "a[aria-label^=Sort]") == []

      assert Floki.find(doc(), "[data-part=sort]") == []

      assert Floki.find(doc(cards ++ [col: [name_col(sortable: false)]]), "[data-part=sort]") ==
               []
    end
  end

  describe "pages" do
    test "each link keeps the sort, the filters and the size" do
      doc = doc(meta: meta(by([filter("age", "36")])), page_size_options: [10, 25])

      assert %{"page" => "3", "page_size" => "25", "filters" => %{"0" => %{"value" => "36"}}} =
               href(doc, "a[aria-label='Next page']")

      assert text(doc, "[role=menuitem]") == ["10 / page", "25 / page"]
      assert Floki.attribute(doc, "#t-pagination", "id") == ["t-pagination"]
    end

    test "one page still says how many results there are, unless it is turned off" do
      one = meta(%{}, %{current_page: 1, total_pages: 1, total_count: 2})
      assert text(doc(meta: one), ".lui-pagination-count") == ["2 results"]
      assert Floki.find(doc(meta: one, pagination: false), ".lui-pagination") == []
    end
  end

  describe "the toolbar" do
    test "is there only when something is in it" do
      for attrs <- [
            [search_field: :name],
            [filter: [entry(:filter, field: :age)]],
            [tab: [entry(:tab, label: "All")]],
            [toolbar: [entry(:toolbar)]],
            [column_settings: true],
            [expandable: true],
            [card: [entry(:card)]],
            [meta: meta(by([filter("age", "36")]))]
          ] do
        assert [_] = Floki.find(doc(attrs), "#t-chrome"), inspect(attrs)
      end

      for attrs <- [[], [column_settings: true, col: [name_col()]], [column_settings: nil]],
          do: assert(Floki.find(doc(attrs), "#t-chrome") == [])
    end

    test "gives the hook what a search needs to build the next URL" do
      params =
        Map.merge(
          by([filter("name", "a", "ilike"), filter("age", "36"), filter("role", "admin")]),
          %{"page" => "2", "order_by" => ["age"]}
        )

      doc =
        doc(
          meta: meta(params),
          search_field: :name,
          filter: [entry(:filter, field: :age)],
          card: [entry(:card)],
          active_view: "cards"
        )

      assert Floki.attribute(doc, "#t-chrome", "data-path") == ["/people"]
      [params] = Floki.attribute(doc, "#t-chrome", "data-params")
      assert Jason.decode!(params) == %{"order_by" => ["age"], "view" => "cards"}

      [kept] = Floki.attribute(doc, "#t-chrome", "data-keep-filters")

      assert Jason.decode!(kept) == [
               %{"field" => "age", "value" => "36", "owned" => true},
               %{"field" => "role", "value" => "admin", "owned" => false}
             ]

      assert Floki.attribute(doc, "[data-part=search]", "value") == ["a"]
      assert Floki.attribute(doc, "[data-part=search]", "data-op") == ["ilike"]
      assert Floki.attribute(doc, "[data-part=search]", "aria-label") == ["Search…"]
    end

    test "a tab replaces the filters on its fields and keeps the others and the search" do
      tabs = [
        entry(:tab, [label: "All", count: 100], fn _ -> nil end),
        entry(:tab, label: "Admins", count: 3, filters: [%{field: "role", value: "admin"}])
      ]

      doc =
        doc(
          meta:
            meta(by([filter("role", "admin"), filter("team", "x"), filter("name", "a", "ilike")])),
          search_field: :name,
          tab: tabs
        )

      assert text(doc, "#t-tabs [role=radio]") == ["All 100", "Admins 3"]
      # The open tab already says the role.
      assert text(doc, ".lui-dt-chip") == ["team: x"]
      assert Floki.attribute(doc, "#t-tabs", "aria-label") == ["Quick filters"]
      assert Floki.attribute(doc, "#t-tabs [role=radio]", "aria-checked") == ["false", "true"]
      assert Floki.attribute(doc, "#t-tabs [role=radio]", "tabindex") == ["-1", "0"]
      [all, admins] = Floki.attribute(doc, "#t-tabs a", "href")
      assert %{"filters" => filters} = query(all)
      assert Map.values(filters) == [filter("team", "x"), filter("name", "a", "ilike")]
      assert %{"filters" => filters} = query(admins)

      assert Map.values(filters) == [
               filter("role", "admin"),
               filter("team", "x"),
               filter("name", "a", "ilike")
             ]

      doc = doc(tab: tabs)
      assert Floki.attribute(doc, "#t-tabs [role=radio]", "aria-checked") == ["true", "false"]
      # The number under the table already says 100.
      assert text(doc, "#t-tabs [role=radio]") == ["All", "Admins 3"]

      # No tab has this role, so it needs its chip.
      doc = doc(meta: meta(by([filter("role", "owner")])), tab: tabs)
      assert Floki.attribute(doc, "#t-tabs [role=radio]", "aria-checked") == ["false", "false"]
      assert text(doc, ".lui-dt-chip") == ["role: owner"]
    end

    test "a tab is on only when its operators are the current ones too" do
      on = fn filters, preset ->
        doc = doc(meta: meta(by(filters)), tab: [entry(:tab, label: "Paid", filters: preset)])
        Floki.attribute(doc, "#t-tabs [role=radio]", "aria-checked") == ["true"]
      end

      paid = [%{field: :status, value: :paid}]
      assert on.([filter("status", "paid")], paid)
      assert on.([filter("status", "paid", "==")], paid)
      refute on.([filter("status", "paid", "!=")], paid)
      assert on.([filter("status", "paid", "!=")], [%{field: :status, op: :!=, value: :paid}])
      refute on.([filter("status", "paid"), filter("status", "new", "!=")], paid)

      assert on.([filter("status", ["a", "b"], "in")], [
               %{field: :status, op: :in, value: [:a, :b]}
             ])
    end

    test "a filter on the field of the search is not the search" do
      filters = [filter("name", "b", "not_ilike"), filter("name", "a", "ilike")]

      doc =
        doc(
          meta: meta(by(filters)),
          search_field: :name,
          filter: [entry(:filter, field: :name, type: :text)]
        )

      assert Floki.attribute(doc, "[data-part=search]", "value") == ["a"]
      assert Floki.attribute(doc, "#t-filter-name", "value") == ["b"]
      assert text(doc, ".lui-dt-chip") == ["name does not contain b"]
      [kept] = Floki.attribute(doc, "#t-chrome", "data-keep-filters")
      assert [%{"value" => "b", "owned" => true}] = Jason.decode!(kept)

      only_search =
        doc(
          meta: meta(by(tl(filters))),
          search_field: :name,
          filter: [entry(:filter, field: :name, type: :text)]
        )

      assert Floki.attribute(only_search, "#t-filter-name", "value") == [""]
    end

    # Enter would submit it, and every change would reach its phx-change.
    test "no control belongs to a form around the table" do
      doc =
        doc(
          card: [entry(:card)],
          active_view: "cards",
          search_field: :name,
          show_checkboxes: true,
          filter: [
            entry(:filter, field: :a),
            entry(:filter, field: :b, type: :text),
            entry(:filter, field: :c, type: :range),
            entry(:filter, field: :d, type: :date_range),
            entry(:filter, field: :e, searchable: true)
            | for(i <- 1..5, do: entry(:filter, field: :"f#{i}"))
          ]
        )

      table =
        doc(
          column_settings: true,
          show_checkboxes: true,
          selected_ids: [1],
          bulk_action: [entry(:bulk_action, label: "Go")]
        )

      for page <- [doc, table] do
        # The search inside a select has no name and handles Enter itself.
        assert Floki.find(
                 page,
                 "input:not([form], [type=hidden], [data-part=search-input]), select:not([form])"
               ) == []

        assert Floki.find(page, "button:not([type=button])") == []
      end
    end

    test "a chip names a filter and removes only that one" do
      filters = [
        filter("role", ["admin", "x"], "in"),
        filter("age", "36", ">="),
        filter("role", "admin", "!="),
        filter("note", "vip", "not_ilike"),
        filter("name", "a", "ilike"),
        filter("team", "")
      ]

      doc =
        doc(
          meta: meta(by(filters)),
          search_field: :name,
          filter: [entry(:filter, field: :role, label: "Role", options: [{"Admin", :admin}])]
        )

      assert text(doc, ".lui-dt-chip") == [
               "Role: Admin, x",
               "age >= 36",
               "Role is not Admin",
               "note does not contain vip"
             ]

      assert Floki.attribute(doc, "[aria-label='Active filters'] a", "aria-label") |> hd() ==
               "Remove filter: Role: Admin, x"

      [_, age | _] = Floki.attribute(doc, ".lui-dt-chip", "href")
      assert %{"filters" => left} = query(age)
      assert left |> Map.values() |> Enum.map(& &1["field"]) == ~w(role role note name team)
    end

    test "ten filters stay in order, and a list of filters is as good as a map" do
      many = for i <- 0..11, do: filter("f#{i}", "v")
      labels = for i <- 0..11, do: "f#{i}: v"
      assert text(doc(meta: meta(by(many))), ".lui-dt-chip") == labels
      assert text(doc(meta: meta(%{"filters" => many})), ".lui-dt-chip") == labels
    end

    test "labels are the caller's" do
      doc =
        doc(
          quick_filters_label: "Schnellfilter",
          active_filters_label: "Aktive Filter",
          filters_label: "Filtern",
          search_placeholder: "Suchen",
          search_field: :name,
          tab: [entry(:tab, label: "Alle")],
          meta: meta(by([filter("age", "36")])),
          filter: [entry(:filter, field: :age)]
        )

      assert [_] = Floki.find(doc, "[aria-label=Schnellfilter]")
      assert [_] = Floki.find(doc, "[aria-label='Aktive Filter']")
      assert text(doc, "#t-filters [data-part=trigger]") == ["Filtern"]
      assert Floki.attribute(doc, "[data-part=search]", "placeholder") == ["Suchen"]
    end
  end

  describe "the filter panel" do
    test "lists the fields, and shows the only one at once" do
      two = doc(filter: [entry(:filter, field: :age, label: "Age"), entry(:filter, field: :role)])
      assert text(two, "[data-part=add-filter]") == ["Age", "role"]

      assert Floki.attribute(two, "[data-filter-editor][hidden]", "data-filter-editor") == [
               "age",
               "role"
             ]

      assert [_] = Floki.find(two, "[data-part=apply-filters][hidden]")
      assert Floki.find(two, "[data-part=filter-search]") == []

      one = doc(filter: [entry(:filter, field: :age)])
      assert [_] = Floki.find(one, ".lui-dt-addfilter[hidden]")

      assert Floki.find(one, "[data-filter-editor][hidden], [data-part=apply-filters][hidden]") ==
               []

      many = doc(filter: for(i <- 1..8, do: entry(:filter, field: :"f#{i}")))
      assert [_] = Floki.find(many, "[data-part=filter-search]")
    end

    test "a select, a text and a range show the filter that is on" do
      filters = [
        filter("role", "admin", "!="),
        filter("note", "vip"),
        filter("age", "18", ">="),
        filter("age", "65", "<=")
      ]

      doc =
        doc(
          meta: meta(by(filters)),
          filter: [
            entry(:filter,
              field: :role,
              label: "Role",
              options: [{"Admin", "admin"}, {"Guest", "guest"}],
              prompt: "Anyone"
            ),
            entry(:filter, field: :note, type: :text, placeholder: "Word"),
            entry(:filter, field: :age, type: :range, label: "Age")
          ]
        )

      assert Floki.attribute(doc, "label[for=t-filter-role]", "for") == ["t-filter-role"]
      assert text(doc, "select#t-filter-role option") == ["Anyone", "Admin", "Guest"]
      assert Floki.attribute(doc, "#t-filter-role option[selected]", "value") == ["admin"]
      assert Floki.attribute(doc, "#t-filter-role", "data-op") == ["!="]

      assert text(doc, "select[data-field=role][data-part=filter-op] option[selected]") == [
               "is not"
             ]

      assert Floki.attribute(doc, "input#t-filter-note", "value") == ["vip"]
      assert Floki.attribute(doc, "input#t-filter-note", "data-op") == ["ilike"]
      assert Floki.attribute(doc, "input#t-filter-note", "placeholder") == ["Word"]
      assert Floki.attribute(doc, "input[data-field=age]", "value") == ["18", "65"]
      assert Floki.attribute(doc, "input[data-field=age]", "data-op") == [">=", "<="]

      assert Floki.attribute(doc, "input[data-field=age]", "aria-label") == [
               "Age, min",
               "Age, max"
             ]
    end

    test "a date range is two date inputs with visible names" do
      doc =
        doc(
          meta: meta(by([filter("day", "2026-01-05", ">=")])),
          filter: [entry(:filter, field: :day, type: :date_range, label: "Day")]
        )

      assert Floki.attribute(doc, "input[type=date]", "value") == ["2026-01-05", ""]
      assert Floki.attribute(doc, "input[type=date]", "data-op") == [">=", "<="]
      assert Floki.attribute(doc, "input[type=date]", "aria-label") == ["Day, from", "Day, to"]
      assert text(doc, ".lui-dt-filterrange label") == ["From", "To"]
      assert text(doc, ".lui-dt-chip") == ["Day >= 2026-01-05"]
    end

    test "several choices, or a search in them, need the select with a list of its own" do
      doc =
        doc(
          meta: meta(by([filter("role", ["admin", "guest"], "in"), filter("team", "b")])),
          filter: [
            entry(:filter, field: :role, multiple: true, options: ~w(admin guest owner)),
            entry(:filter, field: :team, searchable: true, options: ~w(a b))
          ]
        )

      assert Floki.attribute(doc, "[data-part=filter-rich]", "data-op") == ["in", "=="]

      assert Floki.attribute(doc, "[data-field=role] select option[selected]", "value") == [
               "admin",
               "guest"
             ]

      assert Floki.attribute(doc, "[data-field=team] select option[selected]", "value") == ["b"]
      assert [_] = Floki.find(doc, "[data-field=team] [data-part=search-input]")
    end

    # LiveView leaves an ignored element alone while its id is the same.
    test "is a draft that lasts until the filters in the query change" do
      id = fn attrs ->
        [id] =
          doc([filter: [entry(:filter, field: :age, label: "Age")]] ++ attrs)
          |> Floki.attribute(".lui-dt-filterpanel-inner[phx-update=ignore]", "id")

        id
      end

      assert id.([]) == id.(rows: [], meta: meta(%{"page" => "3"}))
      assert id.([]) != id.(meta: meta(by([filter("age", "36")])))
      assert id.([]) != id.(filter: [entry(:filter, field: :age, label: "Years")])
    end
  end

  describe "columns" do
    test "every column but the first can be hidden, by its place in the row" do
      doc =
        doc(
          column_settings: true,
          show_checkboxes: true,
          col: [name_col(), age_col(), entry(:col, label: "Note"), entry(:col)]
        )

      assert text(doc, "#t-columns label") == ["Age", "Note", "Column 5"]

      assert Floki.attribute(doc, "[data-part=column-toggle]", "data-column") == [
               "age",
               "Note",
               "5"
             ]

      cells = Floki.attribute(doc, "[data-part=column-toggle]", "data-cell")
      assert cells == ["3", "4", "5"]
      assert text(doc, "tbody tr:first-child td:nth-child(#{hd(cells)})") == ["36"]
    end

    test "a hidden column is there, unticked, and the page hides it before any script" do
      doc = doc(column_settings: true, col: [name_col(), age_col(hidden: true)])
      assert Floki.find(doc, "[data-part=column-toggle][checked]") == []
      assert text(doc, "td[data-hidden]") == ["36", "41"]
      assert [_] = Floki.find(doc, "th[data-hidden]")
      assert File.read!("assets/css/lantern_ui.css") =~ "display: var(--lui-dt-shown, none)"
    end

    test "a hidden column that nobody could show is an error" do
      hidden = [name_col(), age_col(hidden: true)]
      assert_raise ArgumentError, ~r/column_settings/, fn -> doc(col: hidden) end

      assert_raise ArgumentError, ~r/main/, fn ->
        doc(column_settings: true, col: [name_col(), age_col(hidden: true, main: true)])
      end
    end

    test "stacks when it is narrow, unless the columns or `:stacked` say what shows there" do
      narrow = &(&1 |> doc() |> Floki.attribute(".lui-table-wrap", "data-narrow"))

      assert narrow.(col: [name_col(), age_col()]) == ["stack"]
      assert narrow.(col: [name_col(), age_col(hide_below: "sm")]) == ["scroll"]
      assert narrow.(col: [name_col()], stacked: [entry(:stacked, [], & &1.name)]) == ["scroll"]

      doc = doc(col: [age_col(), name_col(main: true)])
      assert text(doc, "tbody [data-main]") == ["Ada", "Alan"]
      assert Floki.attribute(doc, "tbody [data-label]", "data-label") == ["Age", "Age"]
    end

    test "the main column holds the link, the name, the second line and the arrow, and stays" do
      main = [
        col: [age_col(), name_col(main: true)],
        column_settings: true,
        row_navigate: &"/p/#{&1.id}",
        stacked: [entry(:stacked, [], &"about #{&1.name}")]
      ]

      for depth <- [[], [row_depth: &(&1.id - 1)]] do
        doc = doc(main ++ depth)

        assert Floki.find(
                 doc,
                 "td:first-child a, td:first-child button, td:first-child .lui-dt-stacked"
               ) == []

        assert text(doc, "td:nth-child(2) .lui-dt-stacked") == ["about Ada", "about Alan"]

        assert Floki.attribute(doc, "td:nth-child(2) > a", "aria-labelledby") == [
                 "t-row-1-main",
                 "t-row-2-main"
               ]

        assert [_] =
                 Floki.find(doc, "td:nth-child(2)#t-row-1-main, td:nth-child(2) #t-row-1-main")

        assert length(Floki.find(doc, "td:nth-child(2) [data-part=tree-toggle]")) == length(depth)
        assert Floki.attribute(doc, "[data-part=column-toggle]", "data-column") == ["age"]
        assert Floki.attribute(doc, "[data-part=column-toggle]", "data-cell") == ["1"]
      end
    end

    test "cards have no columns to hide" do
      doc = doc(column_settings: true, active_view: "cards", card: [entry(:card)])
      assert Floki.find(doc, "#t-columns") == []
    end
  end

  describe "layouts" do
    @card [card: [%{__slot__: :card, inner_block: &__MODULE__.card/2}]]
    @list [list_item: [%{__slot__: :list_item, inner_block: &__MODULE__.list/2}]]

    def card(_, row), do: "card #{row.name}"
    def list(_, row), do: "line #{row.name}"

    test "one slot is one layout, and two have a switch" do
      for {attrs, switch, rows} <- [
            {[], [], ["Ada 36", "Alan 41"]},
            {@card, ["Table", "Grid"], ["Ada 36", "Alan 41"]},
            {@list, ["List", "Table"], ["line Ada", "line Alan"]},
            {@card ++ @list, ["List", "Grid"], ["line Ada", "line Alan"]},
            {[col: []] ++ @card, [], ["card Ada", "card Alan"]},
            {[col: []] ++ @list, [], ["line Ada", "line Alan"]},
            {[views: ["cards"]] ++ @card, [], ["card Ada", "card Alan"]},
            {[views: ["unknown"]] ++ @card, ["Table", "Grid"], ["Ada 36", "Alan 41"]}
          ] do
        doc = doc(attrs)
        assert text(doc, "#t-layout [role=radio]") == switch
        assert text(doc, "tbody tr, .lui-dt-card, .lui-dt-list-row") == rows
      end
    end

    test "active_view picks one, and its links keep the query" do
      doc = doc([active_view: "cards", meta: meta(%{"order_by" => ["age"]})] ++ @card)

      assert Floki.attribute(doc, "#t", "data-view") == ["cards"]
      assert Floki.attribute(doc, "#t-layout [role=radio]", "aria-checked") == ["false", "true"]
      assert Floki.attribute(doc, "#t-layout [role=radio]", "tabindex") == ["-1", "0"]

      assert [%{"view" => "table", "order_by" => ["age"]}, %{"view" => "cards"}] =
               doc |> Floki.attribute("#t-layout a", "href") |> Enum.map(&query/1)

      assert %{"view" => "cards"} = href(doc, "a[aria-label='Next page']")
      assert Floki.find(doc, "table") == []

      assert Floki.attribute(doc([active_view: "nonsense"] ++ @card), "#t", "data-view") == [
               "table"
             ]
    end

    test "cards and lines have the actions of the row" do
      action = [row_action: [entry(:row_action, [], &"menu #{&1.id}")]]
      doc = doc([active_view: "cards"] ++ @card ++ action)
      assert Floki.attribute(doc, ".lui-dt-card-band > div", "role") == ["listitem", "listitem"]
      assert text(doc, ".lui-dt-card-actions") == ["menu 1", "menu 2"]

      assert text(doc([active_view: "list"] ++ @list ++ action), ".lui-dt-list-actions") == [
               "menu 1",
               "menu 2"
             ]
    end

    test "a tile has the checkbox and the link of the row" do
      doc =
        doc(
          [
            active_view: "cards",
            card_layout: "tile",
            show_checkboxes: true,
            selected_ids: [2],
            current_id: 1,
            row_navigate: &"/p/#{&1.id}"
          ] ++ @card
        )

      assert Floki.attribute(doc, ".lui-dt-cards", "data-card-layout") == ["tile"]
      assert Floki.attribute(doc, ".lui-dt-card a", "href") == ["/p/1", "/p/2"]
      assert Floki.attribute(doc, ".lui-dt-card input", "phx-value-id") == ["1", "2"]
      assert Floki.attribute(doc, ".lui-dt-card input[checked]", "phx-value-id") == ["2"]
      assert text(doc, ".lui-row-selected") == ["card Alan"]
      assert text(doc, "[aria-current=true]:not(.lui-dropdown-item)") == ["card Ada"]
    end
  end

  describe "bands" do
    defp banded(attrs),
      do: doc([group: [{"Pinned", [hd(@rows)]}, {"None", []}, {"Others", tl(@rows)}]] ++ attrs)

    test "each band with rows is a named group" do
      doc = banded(show_checkboxes: true)
      assert Floki.attribute(doc, "tbody", "aria-label") == ["Pinned", "Others"]
      assert text(doc, "tbody tr") == ["Pinned", "Ada 36", "Others", "Alan 41"]
      assert Floki.attribute(doc, "th[scope=rowgroup]", "colspan") == ["3", "3"]

      cards = banded([active_view: "cards"] ++ @card)
      assert Floki.attribute(cards, "[role=list]", "aria-label") == ["Pinned", "Others"]
      assert text(cards, "[role=listitem]") == ["card Ada", "card Alan"]

      assert text(banded(@list), ".lui-dt-list-row") == ["line Ada", "line Alan"]
    end

    test "one band alone needs no name, and none is empty" do
      doc = doc(group: [{"Pinned", @rows}, {"None", []}])
      assert text(doc, "tbody tr") == ["Ada 36", "Alan 41"]
      assert Floki.attribute(doc, "tbody", "aria-label") == []
      assert text(doc(group: []), ".lui-dt-empty") == ["Nothing here yet"]
    end

    test "with label_lone_group one band alone keeps its name" do
      doc = doc(group: [{"Pinned", @rows}, {"None", []}], label_lone_group: true)
      assert text(doc, "tbody tr") == ["Pinned", "Ada 36", "Alan 41"]
      assert text(doc(group: [], label_lone_group: true), ".lui-dt-empty") == ["Nothing here yet"]
    end
  end

  describe "selecting" do
    defp selecting(attrs),
      do:
        doc(
          [
            bulk_action: [
              entry(:bulk_action,
                label: "Delete",
                event: "delete",
                icon: "trash",
                color: "danger"
              )
            ]
          ] ++ attrs
        )

    test "a bulk action brings the checkboxes, and show_checkboxes decides otherwise" do
      assert length(Floki.find(selecting([]), "input[type=checkbox]")) == 3
      assert Floki.find(selecting(show_checkboxes: false), "input") == []
      assert length(Floki.find(doc(show_checkboxes: true), "input[type=checkbox]")) == 3
    end

    test "the server is told which row, and marks what is selected" do
      for ids <- [[1], MapSet.new([1])] do
        doc = selecting(selected_ids: ids, target: "#here")
        assert Floki.attribute(doc, "td input", "phx-value-id") == ["1", "2"]
        assert Floki.attribute(doc, "td input", "phx-click") == ["toggle_select", "toggle_select"]
        assert Floki.attribute(doc, "td input[checked]", "phx-value-id") == ["1"]
        assert text(doc, ".lui-tr-selected") == ["Ada 36"]
        assert Floki.find(doc, "th input[checked]") == []
        assert Floki.attribute(doc, "th input", "phx-click") == ["select_all_page"]

        assert text(doc, ".lui-dt-bulkcount") == ["1 selected"]
        assert text(doc, ".lui-dt-bulkbar button") == ["Select all 100", "Clear", "Delete"]

        assert Floki.attribute(doc, ".lui-dt-bulkbar button", "phx-click") == [
                 "select_all_matching",
                 "clear_selection",
                 "delete"
               ]

        assert Floki.find(doc, "[phx-click]:not([phx-target='#here'])") == []
      end

      assert [_] = Floki.find(selecting(selected_ids: [1, 2]), "th input[checked]")
      assert Floki.find(selecting([]), ".lui-dt-bulkbar") == []
      assert Floki.find(selecting(selected_ids: nil), ".lui-dt-bulkbar") == []
    end

    test "the header box says when some rows are selected" do
      state = fn attrs ->
        doc = selecting(attrs)
        {Floki.find(doc, "th input[checked]") != [], Floki.find(doc, "th input[data-some]") != []}
      end

      assert state.(selected_ids: []) == {false, false}
      assert state.(selected_ids: [1]) == {false, true}
      assert state.(selected_ids: [1, 2]) == {true, false}
      # Another page has the selected row.
      assert state.(selected_ids: [9]) == {false, false}
      assert state.(all_matching?: true, excluded_ids: [1]) == {false, true}
      assert state.(rows: [], selected_ids: [1]) == {false, false}
      assert Floki.attribute(selecting([]), "#t", "phx-hook") == ["LanternRowClick"]
    end

    test "every checkbox is named by its row, and every event says which table" do
      for layout <- [[], [active_view: "list"] ++ @list, [active_view: "cards"] ++ @card] do
        doc =
          selecting(
            [selected_ids: [1], placeholder: [entry(:placeholder, label: "Add", event: "add")]] ++
              layout
          )

        names =
          for id <- Floki.attribute(doc, ".lui-dt-check", "aria-labelledby"),
              do: text(doc, "##{id}")

        assert [[ada], [alan]] = names
        assert ada =~ "Ada"
        assert alan =~ "Alan"
        assert Floki.find(doc, "[phx-click]:not([phx-value-table=t])") == []
      end
    end

    test "the bar comes after the rows, and not when a filter hides them all" do
      doc = selecting(selected_ids: [1])
      assert [_] = Floki.find(doc, ".lui-table-wrap ~ .lui-dt-bulkbar")
      assert Floki.find(selecting(rows: [], selected_ids: [1]), ".lui-dt-bulkbar") == []
    end

    test "everything can be selected, except some" do
      doc =
        selecting(
          all_matching?: true,
          excluded_ids: [2],
          selection_label: "%{count} gewählt",
          clear_label: "Keine"
        )

      assert Floki.attribute(doc, "td input[checked]", "phx-value-id") == ["1"]
      assert text(doc, ".lui-dt-bulkcount") == ["99 gewählt"]
      assert text(doc, ".lui-dt-bulkbar button") == ["Keine", "Delete"]
      assert Floki.find(doc, "th input[checked]") == []
      assert [_] = Floki.find(selecting(all_matching?: true), "th input[checked]")

      none =
        selecting(all_matching?: true, excluded_ids: [1, 2], meta: meta(%{}, %{total_count: 2}))

      assert Floki.find(none, ".lui-dt-bulkbar") == []
    end

    test "cards, tiles and lines are marked like a row, with the same events" do
      for {layout, attrs} <- [
            {"cards", [card: [entry(:card, [], & &1.name)], card_layout: "tile"]},
            {"cards", [card: [entry(:card, [], & &1.name)]]},
            {"list", [list_item: [entry(:list_item, [], & &1.name)]]}
          ] do
        doc = selecting([active_view: layout, target: "#here", selected_ids: [1]] ++ attrs)
        assert Floki.find(doc, "[phx-click]:not([phx-target='#here'])") == []

        doc =
          selecting(
            [active_view: layout, all_matching?: true, excluded_ids: [2], current_id: 2] ++ attrs
          )

        assert text(doc, "[aria-current=true].lui-row-current") == ["Alan"]

        assert text(doc, ".lui-row-selected") == ["Ada"]
        assert Floki.attribute(doc, ".lui-dt-check[checked]", "phx-value-id") == ["1"]
      end
    end

    test "every row is marked when everything but one is selected" do
      doc = selecting(all_matching?: true, excluded_ids: [2])
      assert text(doc, ".lui-tr-selected") == ["Ada 36"]
    end

    test "the header box of a stream follows all_matching?, as its rows are not known" do
      stream = Phoenix.LiveView.LiveStream.new(:rows, 0, @rows, [])
      assert [_] = Floki.find(selecting(rows: stream, all_matching?: true), "th input[checked]")
      assert Floki.find(selecting(rows: stream, selected_ids: [1, 2]), "th input[checked]") == []
    end

    test "row_id names a row that has no id" do
      doc =
        selecting(
          rows: [%{name: "Ada", age: 1}],
          row_id: & &1.name,
          selected_ids: ["Ada"],
          current_id: "Ada"
        )

      assert Floki.attribute(doc, "td input[checked]", "phx-value-id") == ["Ada"]
      assert text(doc, "tr[aria-current=true]:not(.lui-dropdown-item)") == ["Ada 1"]
    end
  end

  describe "a row" do
    test "current_id marks one, whatever type the id has" do
      doc = doc(current_id: "2")
      assert text(doc, "tr[aria-current=true].lui-row-current") == ["Alan 41"]
      assert Floki.find(doc, ".lui-tr-selected") == []

      for layout <- [@list, [active_view: "cards"] ++ @card] do
        doc = doc([current_id: 2] ++ layout)

        assert [_] =
                 Floki.find(doc, ".lui-row-current[aria-current=true]:not(.lui-dropdown-item)")

        assert [_] = Floki.find(doc, "[aria-current=true]:not(.lui-dropdown-item)")
      end
    end

    test "row_navigate and row_patch are one real link, named by the first cell" do
      for {attrs, kind} <- [
            {[
               row_navigate: &"/p/#{&1.id}",
               row_patch: &"/x/#{&1.id}",
               row_click: fn _ -> JS.push("x") end
             ], "redirect"},
            {[row_patch: &"/p/#{&1.id}"], "patch"}
          ],
          layout <- [[], @list] do
        doc = doc(attrs ++ layout)
        assert Floki.attribute(doc, "a.lui-row-link", "href") == ["/p/1", "/p/2"]
        assert doc |> Floki.attribute("a.lui-row-link", "data-phx-link") |> Enum.uniq() == [kind]
        [first, _] = Floki.attribute(doc, "a.lui-row-link", "aria-labelledby")
        assert [name] = text(doc, "##{first}")
        assert name =~ "Ada"
        assert Floki.find(doc, "[data-row-click], [tabindex='0'][data-lantern-list-item]") == []
        assert Floki.find(doc, "[phx-hook=LanternRowClick]") == []
        # Arrow keys put the focus on a row, and a patch may not take that away.
        assert Floki.attribute(doc, "[data-lantern-list-item]", "tabindex") == ["-1", "-1"]
      end
    end

    test "row_click runs a command from the row, which is then a tab stop" do
      doc = doc(row_click: &(&1.id == 1 && JS.push("open", value: %{id: &1.id})))
      assert Floki.attribute(doc, "#t", "phx-hook") == ["LanternRowClick"]
      assert text(doc, "tr[tabindex='0'].lui-row-linked") == ["Ada 36"]
      assert [command] = Floki.attribute(doc, "tr", "data-row-click")
      assert command =~ "open"
      assert Floki.find(doc, "a.lui-row-link") == []

      for layout <- [@list, [active_view: "cards", card_layout: "tile"] ++ @card] do
        doc = doc([row_click: &(&1.id == 1 && JS.push("open"))] ++ layout)

        assert [_] =
                 Floki.find(doc, "[data-row-click][tabindex='0'].lui-row-linked")

        assert [_] = Floki.find(doc, "[data-row-click]")

        assert length(Floki.find(doc, "[data-lantern-list-item]")) ==
                 if(layout == @list, do: 1, else: 0)
      end
    end

    test "nothing about a plain row says that it can be clicked" do
      assert Floki.find(doc(), "#t[phx-hook], .lui-row-linked, .lui-row-link, tr[tabindex]") == []
    end

    test "row_toggle opens a detail across the table" do
      doc =
        doc(
          row_toggle: &JS.push("toggle", value: %{id: &1.id}),
          row_expanded: &(&1.id == 2),
          row_detail: [entry(:row_detail, [], &"about #{&1.name}")],
          group: [{"One", [hd(@rows)]}, {"Two", tl(@rows)}],
          placeholder: [entry(:placeholder, label: "Add", event: "add")],
          column_settings: true,
          target: "#here"
        )

      assert Floki.attribute(doc, "[scope=rowgroup], .lui-tr-placeholder td", "colspan") ==
               ["3", "3", "3"]

      # The button is the first cell, so the second column is the third one.
      assert Floki.attribute(doc, "[data-part=column-toggle]", "data-cell") == ["3"]
      assert Floki.find(doc, "[phx-click=add]:not([phx-target='#here'])") == []

      assert [closed, open] = Floki.find(doc, "button[aria-label=Details]")
      assert Floki.raw_html(closed) =~ icon("chevron-right")
      assert Floki.raw_html(open) =~ icon("chevron-down")

      assert Floki.attribute(doc, "button[aria-label=Details]", "aria-expanded") == [
               "false",
               "true"
             ]

      # The other detail is not on the page, so nothing may point at it.
      assert Floki.attribute(doc, "button[aria-label=Details]", "aria-controls") == [
               "t-row-2-detail"
             ]

      assert text(doc, "tr#t-row-2-detail > td[colspan='3']") == ["about Alan"]
      assert Floki.find(doc, "#t-row-1-detail") == []
    end

    test "a row without a command of row_toggle has no arrow, and keeps the place of it" do
      doc =
        doc(
          row_toggle: &if(&1.id == 2, do: JS.push("toggle")),
          row_detail: [entry(:row_detail, [], &"about #{&1.name}")]
        )

      assert length(Floki.find(doc, "td.lui-td-toggle")) == 2
      assert length(Floki.find(doc, "td.lui-td-toggle > button")) == 1
    end

    test "without row_toggle there is no column of arrows, and row_expanded still opens a row" do
      doc =
        doc(
          row_click: &JS.push("toggle", value: %{id: &1.id}),
          row_expanded: &(&1.id == 2),
          row_detail: [entry(:row_detail, [], &"about #{&1.name}")]
        )

      assert Floki.find(doc, ".lui-td-toggle, .lui-th-toggle") == []
      assert text(doc, "tr#t-row-2-detail > td[colspan='2']") == ["about Alan"]
    end

    test "align and quick_filters_scroll are marks for the CSS" do
      tabs = [tab: [entry(:tab, label: "All")]]
      assert Floki.attribute(doc(align: "top"), ".lui-table-wrap", "data-align") == ["top"]
      assert Floki.find(doc(tabs), "[data-scroll]") == []
      doc = doc([quick_filters_scroll: true] ++ tabs)
      assert length(Floki.find(doc, ".lui-dt-quickfilters[data-scroll]")) == 1
    end
  end

  test "the overview folds, and shows numbers and content of your own" do
    doc =
      doc(
        overview: [entry(:overview, [], fn _ -> "A chart" end)],
        stat: [
          entry(:stat,
            label: "Open",
            value: 18,
            description: "Today",
            href: "/open",
            inner_block: nil
          ),
          entry(:stat, [label: "Own", value: 1], fn _ -> "two" end)
        ]
      )

    assert Floki.attribute(doc, "#t-overview", "phx-hook") == ["LanternCollapse"]
    assert Floki.attribute(doc, "#t-overview button", "aria-controls") == ["t-overview-body"]
    assert [body] = text(doc, "#t-overview-body")
    assert body =~ "A chart"
    assert body =~ "18"
    assert body =~ "two"
    assert Floki.attribute(doc, "#t-overview a", "href") == ["/open"]
    assert Floki.find(doc(), "#t-overview") == []
  end

  describe "expandable" do
    test "a button goes to the whole window and back, and keeps the query" do
      for {expanded, name, param} <- [
            {false, "Expand table", "1"},
            {true, "Exit expand", nil},
            {nil, "Expand table", "1"}
          ] do
        doc =
          doc(
            expandable: true,
            expanded: expanded,
            overview: [entry(:overview)],
            meta: meta(%{"order_by" => ["age"]})
          )

        query = href(doc, "a[aria-label='#{name}']")
        assert query["expand"] == param
        assert [link] = Floki.find(doc, "[data-part=expand]")
        name = if expanded, do: "arrows-pointing-in", else: "arrows-pointing-out"
        assert Floki.raw_html(link) =~ icon(name)
        assert text(doc, "[role=tooltip] kbd") == [if(expanded, do: "Esc", else: "⇧E")]
        assert Floki.attribute(doc, "#t-chrome", "data-expandable") == ["true"]
        assert query["order_by"] == ["age"]

        assert length(Floki.find(doc, "#t.lui-datatable-expanded")) ==
                 if(expanded, do: 1, else: 0)

        assert length(Floki.find(doc, "#t-overview[hidden]")) == if(expanded, do: 1, else: 0)

        assert Floki.attribute(doc, "#t-chrome", "data-expanded") ==
                 if(expanded, do: ["true"], else: [])
      end
    end

    test "paging stays expanded" do
      assert %{"expand" => "1"} =
               href(doc(expandable: true, expanded: true), "a[aria-label='Next page']")
    end

    test "expanded alone does nothing" do
      doc = doc(expanded: true, search_field: :name)
      assert Floki.find(doc, ".lui-datatable-expanded, [data-expandable], [data-expanded]") == []
    end
  end

  test "row_menu is a named button that opens the actions" do
    assigns = %{}

    doc =
      ~H"""
      <.row_menu id="m" label="Actions for Ada" class="wide" data-x="1">
        <button>Edit</button>
      </.row_menu>
      <.row_menu id="n"><button>Edit</button></.row_menu>
      """
      |> rendered_to_string()
      |> Floki.parse_document!()

    assert Floki.attribute(doc, "button.lui-row-menu-trigger", "aria-label") == [
             "Actions for Ada",
             "Row actions"
           ]

    assert Floki.attribute(doc, "#m", "data-x") == ["1"]
    assert text(doc, "#m [data-part=content] button") == ["Edit"]
  end

  # The space for the bars of a page would push the header over the first rows of such a box.
  test "in a box that clips, the header leaves no space for the bars of the page" do
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ "top: var(--lui-table-top, 0px)"

    assert [_, parents] =
             Regex.run(~r/:where\((.*)\) > \.lui-datatable \{\s*--lui-table-top/, css)

    refute parents =~ "card"
    assert length(String.split(css, "--lui-table-top:")) == 3
  end

  test "the title is over the overview" do
    doc = doc(title: "People", overview: [entry(:overview)])
    assert [_] = Floki.find(doc, ".lui-dt-header + #t-overview")
  end

  test "a card is a link, or runs a command, like a row" do
    card = [active_view: "cards"] ++ @card
    doc = doc([row_navigate: &"/p/#{&1.id}"] ++ card)
    assert Floki.attribute(doc, ".lui-dt-card a.lui-row-link", "href") == ["/p/1", "/p/2"]

    doc = doc([row_click: fn _ -> JS.push("open") end] ++ card)
    assert length(Floki.find(doc, ".lui-dt-card[data-row-click][tabindex='0']")) == 2
  end

  # A caller's value is often nil: `selected_ids={@selection && @selection.ids}`.
  for {name, %{attrs: attrs}} <- DataTable.__components__(),
      name in [:data_table, :row_menu],
      %{required: false, type: type, name: attr} <- attrs,
      type != :global do
    test "#{name} with #{attr}={nil} is the default" do
      if unquote(name) == :row_menu do
        items = [entry(:inner_block, [], fn _ -> "x" end)]

        attrs = %{id: "t", inner_block: items}

        assert render_component(&row_menu/1, Map.put(attrs, unquote(attr), nil)) ==
                 render_component(&row_menu/1, attrs)
      else
        for layout <- [[], @card ++ [active_view: "cards", card_layout: "tile"], @list] do
          parts = [
            expandable: true,
            column_settings: true,
            search_field: :name,
            bulk_action: [entry(:bulk_action, label: "Go")],
            filter: [entry(:filter, field: :age)]
          ]

          attrs = Keyword.delete(parts ++ layout, unquote(attr))
          same = &String.replace(&1, ~r/lui-tooltip-\d+/, "")
          # `render_component` leaves out the default that `rows` has in a template.
          default = if unquote(attr) == :rows, do: [rows: []], else: []
          assert same.(html(attrs ++ [{unquote(attr), nil}])) == same.(html(attrs ++ default))
        end
      end
    end
  end

  describe "a patch" do
    defp page(assigns) do
      ~H"""
      <.data_table
        id="t"
        rows={@rows}
        meta={@meta}
        path="/people"
        selected_ids={@selected_ids}
        current_id={@current_id}
        search_field={:name}
      >
        <:filter field={:age} label="Age" options={[1, 2]} />
        <:tab label="All" />
        <:col :let={row} label="Name" field={:name} sortable>{row.name}</:col>
        <:col :let={row} label="Age" field={:age} sortable>{row.age}</:col>
        <:bulk_action label="Delete" event="delete" />
      </.data_table>
      """
    end

    defp patch(changes, before \\ %{}) do
      rows = for i <- 1..50, do: %{id: i, name: "Row #{i}", age: i}
      assigns = %{__changed__: nil, rows: rows, meta: meta(), selected_ids: [], current_id: nil}
      assigns = Map.merge(assigns, before)

      {first, prints, components} =
        Diff.render(%Socket{}, page(assigns), Diff.new_fingerprints(), Diff.new_components())

      changed = Map.new(changes, fn {key, _} -> {key, true} end)
      assigns = assigns |> Map.merge(Map.new(changes)) |> Map.put(:__changed__, changed)
      {diff, _, _} = Diff.render(%Socket{}, page(assigns), prints, components)

      {byte_size(Jason.encode!(diff)), byte_size(Jason.encode!(first)),
       inspect(diff, limit: :infinity)}
    end

    test "of one row sends that row, not the toolbar, the headers or the other rows" do
      rows = for i <- 1..50, do: %{id: i, name: "Row #{i}", age: if(i == 11, do: 999, else: i)}
      {size, _first, diff} = patch(rows: rows)
      assert diff =~ "999"
      refute diff =~ "Row 12"
      assert size < 500
    end

    test "of the page sends the links of the pages and headers, and no row" do
      {size, first, diff} = patch(meta: meta(%{}, %{current_page: 3}))
      assert diff =~ "page=4"
      refute diff =~ "Row 1"
      assert size < first / 10
    end

    test "of the selection sends the rows that it marks" do
      {size, _first, diff} = patch([selected_ids: [1, 7]], %{selected_ids: [1]})
      assert diff =~ "lui-tr-selected"
      refute diff =~ "Row 7"
      # With every row in it this was over 2,000.
      assert size < 500
    end

    test "of the marked row sends no text of any row" do
      {_size, _first, diff} = patch(current_id: 7)
      assert diff =~ "lui-row-current"
      refute diff =~ "Row 1"
    end
  end

  defmodule StreamLive do
    use Phoenix.LiveView
    use LanternUI

    # A row has one DOM id, so each table on the page has a stream of its own.
    @streams [:people, :plain, :lines, :tiles]

    def mount(_params, _session, socket) do
      rows = [%{id: 1, name: "Ada"}, %{id: 2, name: "Alan"}]
      {:ok, socket |> assign(count: 2) |> each(&stream(&1, &2, rows))}
    end

    def handle_info({:insert, row, opts}, socket),
      do:
        {:noreply, socket |> update(:count, &(&1 + 1)) |> each(&stream_insert(&1, &2, row, opts))}

    def handle_info({:update, row}, socket),
      do: {:noreply, each(socket, &stream_insert(&1, &2, row))}

    def handle_info({:delete, row}, socket),
      do: {:noreply, socket |> update(:count, &(&1 - 1)) |> each(&stream_delete(&1, &2, row))}

    defp each(socket, fun), do: Enum.reduce(@streams, socket, &fun.(&2, &1))

    def render(assigns) do
      ~H"""
      <.data_table
        id="data"
        rows={@streams.people}
        meta={%{total_count: @count, current_page: 1, total_pages: 1}}
        path="/"
        show_checkboxes
        row_navigate={&"/p/#{&1.id}"}
        row_indent={&rem(&1.id + 1, 2)}
      >
        <:col :let={person} label="Name">{person.name}</:col>
        <:empty>Nobody</:empty>
      </.data_table>
      <.table id="plain">
        <.table_body id="plain-rows" phx-update="stream">
          <.table_row :for={{id, person} <- @streams.plain} id={id}>
            <:cell>{person.name}</:cell>
          </.table_row>
        </.table_body>
      </.table>
      <.data_table
        :for={
          {view, id, rows} <- [
            {"list", "list", @streams.lines},
            {"cards", "grid", @streams.tiles}
          ]
        }
        id={id}
        rows={rows}
        meta={%{total_count: @count, current_page: 1, total_pages: 1}}
        path="/"
        active_view={view}
      >
        <:list_item :let={person}>{person.name}</:list_item>
        <:card :let={person}>{person.name}</:card>
      </.data_table>
      """
    end
  end

  describe "a stream" do
    @endpoint LanternUI.TestEndpoint
    @tables ["#data-rows > tr", "#plain-rows > tr", "#list-rows > div", "#grid-rows > div"]

    setup do
      {:ok, view, _html} = live_isolated(Phoenix.ConnTest.build_conn(), StreamLive)
      %{view: view}
    end

    defp names(view, rows) do
      view |> render() |> Floki.parse_document!() |> text(rows)
    end

    test "inserts, updates and deletes one row, in a table and in every layout", %{view: view} do
      for rows <- @tables, do: assert(names(view, rows) == ["Ada", "Alan"])

      send(view.pid, {:insert, %{id: 3, name: "Grace"}, at: 0})

      for rows <- @tables, do: assert(names(view, rows) == ["Grace", "Ada", "Alan"])

      send(view.pid, {:update, %{id: 1, name: "Ada L."}})
      send(view.pid, {:delete, %{id: 2}})

      for rows <- @tables, do: assert(names(view, rows) == ["Grace", "Ada L."])
    end

    test "moves rows in, also one that comes later", %{view: view} do
      send(view.pid, {:insert, %{id: 4, name: "Edith"}, []})
      doc = view |> render() |> Floki.parse_document!()
      assert Floki.attribute(doc, "#data-rows > tr", "data-depth") == ~w(0 1 1)
    end

    test "is empty when the count is, and full again after", %{view: view} do
      assert names(view, ".lui-dt-empty") == []
      send(view.pid, {:delete, %{id: 1}})
      send(view.pid, {:delete, %{id: 2}})
      assert names(view, "#data .lui-dt-empty") == ["Nobody"]
      assert names(view, "#data-rows > tr") == []
      send(view.pid, {:insert, %{id: 4, name: "Edith"}, []})
      assert names(view, "#data .lui-dt-empty") == []
      assert names(view, "#data-rows > tr") == ["Edith"]
    end

    test "each row has one link and one checkbox with its id", %{view: view} do
      doc = view |> render() |> Floki.parse_document!()
      assert Floki.attribute(doc, "#data-rows a", "href") == ["/p/1", "/p/2"]
      assert Floki.attribute(doc, "#data-rows input", "phx-value-id") == ["1", "2"]
    end
  end

  describe "rows that are not there" do
    test "loading keeps the titles and the toolbar, and holds the place of the rows" do
      doc =
        doc(
          rows: [],
          loading: 3,
          search_field: :name,
          meta: meta(%{}, %{total_count: 0}),
          bulk_action: [entry(:bulk_action, label: "Delete", event: "delete")],
          second_line: [entry(:second_line)]
        )

      assert [_, "Name" <> _, "Age" <> _] = text(doc, "th.lui-th")
      assert Floki.find(doc, "[data-part=search]") != []
      assert Floki.attribute(doc, "#t", "aria-busy") == ["true"]
      assert length(Floki.find(doc, "tbody[aria-hidden=true] > tr")) == 3
      # A box for the checkbox, one bar for a cell and two for the main one.
      assert length(Floki.find(doc, "tbody[aria-hidden=true] > tr:first-child > td")) == 3
      assert length(Floki.find(doc, "tbody > tr:first-child > [data-main] .lui-skeleton")) == 2
      assert Floki.find(doc, ".lui-dt-empty, .lui-dt-pagination, tbody input") == []
    end

    test "what was there is hidden, not removed, so a stream keeps its rows" do
      doc = doc(loading: true)
      assert length(Floki.find(doc, "tbody[aria-hidden=true] > tr")) == 8
      assert [_] = Floki.find(doc, "tbody[hidden]:not([aria-hidden])")
      assert Floki.find(doc(), "tbody[hidden]") == []
    end

    test "cards and lines wait too" do
      card = [col: [], card: [entry(:card, [], & &1.name)], loading: 2]
      assert length(Floki.find(doc(card), ".lui-dt-card[aria-hidden]")) == 2
      line = [col: [], list_item: [entry(:list_item, [], & &1.name)], loading: 2]
      assert length(Floki.find(doc(line), ".lui-dt-list-row[aria-hidden]")) == 2
      assert length(Floki.find(doc(line), ".lui-dt-list[hidden]")) == 1
    end

    test "faded rows stand above the first words, and not when a filter finds nothing" do
      none = [rows: [], empty: [entry(:empty, [], fn _ -> "Invite someone" end)]]
      first = doc([empty_rows: true] ++ none)
      assert length(Floki.find(first, "[data-faded] tbody[aria-hidden] > tr")) == 5
      assert text(first, ".lui-dt-empty") == ["Invite someone"]
      assert Floki.attribute(first, "#t", "aria-busy") == []

      filtered = doc([empty_rows: true, meta: meta(by([filter("name", "x")]))] ++ none)
      assert Floki.find(filtered, "[data-faded], tbody[aria-hidden]") == []
      assert Floki.find(doc(none), "[data-faded], tbody[aria-hidden]") == []
      assert Floki.find(doc(empty_rows: true), "[data-faded], tbody[aria-hidden]") == []
    end
  end

  test "the second line is under the main cell, in a tree too, and a phone keeps its own" do
    second = [entry(:second_line, [], &"Knows #{&1.name}")]
    stacked = [entry(:stacked, [], & &1.age)]

    for more <- [[], [row_depth: fn _ -> 0 end]] do
      doc = doc([second_line: second, stacked: stacked] ++ more)
      assert text(doc, "[data-main] .lui-dt-second") == ["Knows Ada", "Knows Alan"]
      assert text(doc, "[data-main] .lui-dt-stacked") == ["36", "41"]
    end

    assert Floki.find(doc(), ".lui-dt-second") == []
  end

  describe "rows that cannot be selected" do
    @first [
      row_selectable: &__MODULE__.ada?/1,
      bulk_action: [%{__slot__: :bulk_action, inner_block: nil, label: "Delete", event: "delete"}]
    ]

    test "have no checkbox, and the box above does not wait for them" do
      doc = doc(@first ++ [selected_ids: [1]])
      assert Floki.attribute(doc, "tbody input", "phx-value-id") == ["1"]
      # Its cell stays, so the columns do.
      assert length(Floki.find(doc, "tbody .lui-td-check")) == 2
      assert [_] = Floki.find(doc, ".lui-th-check input[checked]")

      all = doc(@first ++ [all_matching?: true])
      assert length(Floki.find(all, ".lui-tr-selected")) == 1
    end

    test "cards and lines have none either" do
      for slot <- [:card, :list_item] do
        doc = doc([{slot, [entry(slot, [], & &1.name)]}, col: []] ++ @first)
        assert Floki.attribute(doc, "input", "phx-value-id") == ["1"]
      end
    end

    test "all of them is only offered when the page says how many that are" do
      refute html(@first ++ [selected_ids: [1]]) =~ "select_all_matching"
      assert html(@first ++ [selected_ids: [1], selectable_count: 40]) =~ "Select all 40"

      all = html(@first ++ [all_matching?: true, selectable_count: 40, excluded_ids: [2]])
      assert all =~ "39 selected"
    end
  end

  def ada?(row), do: row.id == 1

  test "the count says what it counts" do
    label = {"1 person", "%{count} people"}
    assert text(doc(count_label: label), ".lui-pagination-count") == ["100 people"]
    one = doc(count_label: label, meta: meta(%{}, %{total_count: 1}))
    assert text(one, ".lui-pagination-count") == ["1 person"]
    assert text(doc(), ".lui-pagination-count") == ["100 results"]
  end

  describe "filter_picker" do
    @filters [
      %{__slot__: :filter, inner_block: nil, field: :role, label: "Role", options: ~w(dev ops)},
      %{
        __slot__: :filter,
        inner_block: nil,
        field: :team,
        label: "Team",
        multiple: true,
        options: [{"Red", 1}, %{label: "Blue", value: 2, count: 7}]
      }
    ]

    defp picker(filters, more \\ []) do
      doc([filter_picker: true, filter: @filters, meta: meta(by(filters))] ++ more)
    end

    # The filters in the address behind a press.
    defp pressed(doc, id) do
      [["patch", %{"href" => "/people" <> query}]] =
        doc |> Floki.attribute("##{id}", "phx-click") |> hd() |> Jason.decode!()

      query |> String.trim_leading("?") |> Plug.Conn.Query.decode() |> filters()
    end

    defp filters(query),
      do: for({_, f} <- Enum.sort(query["filters"] || %{}), do: {f["field"], f["op"], f["value"]})

    test "a mark in front of the choices of its own filter" do
      icon = %{__slot__: :filter_icon, field: :role, inner_block: fn _, o -> "[#{o.value}]" end}
      doc = picker([], filter_icon: [icon])
      assert text(doc, "#t-filters-role-dev") == ["[dev] dev"]
      assert text(doc, "#t-filters-team-1") == ["Red"]
    end

    test "the button has a line around it only when asked" do
      variant = &Floki.attribute(&1, ".lui-filter-bar .lui-btn", "data-variant")
      assert variant.(picker([])) == ["ghost"]
      assert variant.(picker([], filters_variant: "outline")) == ["outline"]
    end

    test "a press applies one, and takes it away when it is on" do
      doc = picker([filter("role", "dev"), filter("age", "3", ">")])
      other = {"age", ">", "3"}
      assert pressed(doc, "t-filters-role-ops") == [other, {"role", "==", "ops"}]
      assert pressed(doc, "t-filters-role-dev") == [other]
      assert Floki.attribute(doc, "#t-filters-role-dev", "aria-selected") == ["true"]
      assert Floki.find(doc, "[data-part=apply-filters]") == []
    end

    test "with several choices a press adds to them" do
      doc = picker([filter("team", ["1"], "in")])
      assert pressed(doc, "t-filters-team-2") == [{"team", "in", ["1", "2"]}]
      assert pressed(doc, "t-filters-team-1") == []
      assert text(doc, "#t-filters-team-2 .lui-filter-bar-count") == ["7"]
    end

    test "a filter with another operator is not the one in the list, and a press replaces it" do
      doc = picker([filter("role", "dev", "!=")])
      assert Floki.attribute(doc, "#t-filters-role-dev", "aria-selected") == ["false"]
      assert pressed(doc, "t-filters-role-dev") == [{"role", "==", "dev"}]
    end

    test "the search on the same field stays" do
      doc = picker([filter("role", "d", "ilike")], search_field: :role)
      assert {"role", "ilike", "d"} in pressed(doc, "t-filters-role-ops")
    end

    test "what is on is after the controls, and Clear all leaves the search" do
      on = [filter("role", "dev"), filter("name", "a", "ilike"), filter("team", ["2"], "in")]
      doc = picker(on, search_field: :name)

      assert text(doc, ".lui-dt-chromerow > :last-child .lui-dt-chip") == [
               "Role: dev",
               "Team: Blue"
             ]

      [href] = Floki.attribute(doc, "[data-part=clear-filters]", "href")

      assert href |> URI.parse() |> Map.get(:query) |> Plug.Conn.Query.decode() |> filters() == [
               {"name", "ilike", "a"}
             ]

      assert Floki.find(picker([]), "[data-part=clear-filters]") == []
      # Without the picker it stays as it was.
      assert Floki.find(doc(filter: @filters, meta: meta(by(on))), "[data-part=clear-filters]") ==
               []
    end

    test "a filter without options is an error" do
      age = %{__slot__: :filter, inner_block: nil, field: :age, type: :range}
      assert_raise ArgumentError, ~r/:age needs options/, fn -> picker([], filter: [age]) end
    end

    test "the foot of the panel is there with both" do
      foot = [entry(:filter_footer, [], fn _ -> "Two lines" end)]

      for picker? <- [true, false] do
        doc = doc(filter_picker: picker?, filter: @filters, filter_footer: foot)
        assert text(doc, "#t-filters .lui-filter-bar-footer") == ["Two lines"]
        # Not in the draft, where no update of the server arrives.
        assert Floki.find(doc, "[phx-update=ignore] .lui-filter-bar-footer") == []
      end

      assert Floki.find(doc(filter: @filters), ".lui-filter-bar-footer") == []
    end
  end

  describe "a board" do
    @board [%{__slot__: :board, inner_block: &__MODULE__.board/2}]
    def board(_changed, _arg), do: "The board"

    test "is another view under the same controls, without what belongs to rows" do
      on = [
        board: @board,
        active_view: "board",
        search_field: :name,
        column_settings: true,
        selected_ids: [1],
        rows: []
      ]

      doc = doc(on)
      assert text(doc, ".lui-dt-board") == ["The board"]
      assert text(doc, "#t-layout a") == ["Table", "Board"]
      assert Floki.find(doc, "[data-part=search]") != []

      assert Floki.find(
               doc,
               "table, #t-columns, .lui-dt-sort, .lui-dt-bulkbar, .lui-dt-empty, .lui-dt-pagination"
             ) == []
    end

    test "is not what shows first, and takes the second place" do
      assert Floki.find(doc(board: @board), "table") != []
      doc = doc(board: @board, card: [entry(:card, [], & &1.name)])
      assert text(doc, "#t-layout a") == ["Table", "Board"]
    end
  end

  test "simple_phone marks the table for the style sheet" do
    assert Floki.attribute(doc(simple_phone: true), "#t", "data-simple-phone") != []
    assert Floki.attribute(doc(), "#t", "data-simple-phone") == []
  end

  test "ignores what is not a filter in the address" do
    good = %{"field" => "name", "op" => "!=", "value" => "Ada"}

    for bad <- ["x", ["x"], %{"field" => "name", "value" => %{"a" => "b"}}, %{"op" => [["a"]]}],
        filters <- [%{"0" => bad, "1" => good}, [bad, good]] do
      doc =
        doc(
          meta: meta(%{"filters" => filters}),
          search_field: :name,
          tab: [%{__slot__: :tab, label: "All", inner_block: nil}],
          filter: [%{__slot__: :filter, field: :name, label: "Name", inner_block: nil}]
        )

      assert doc |> Floki.text() |> squish() =~ "Name is not Ada"
    end

    assert [_] = Floki.find(doc(meta: meta(%{"filters" => "x"})), "table")
  end

  # The Tailwind file declares these for apps that had them. In the plain theme they would turn
  # the chips into pills and put a shadow under the active tab.
  test "the plain theme leaves chips and tabs as they are" do
    theme = File.read!("assets/css/lantern_ui_theme.css")
    refute theme =~ ~r/--lantern-(radius-full|shadow-sm|shadow-lg):/
  end
end
