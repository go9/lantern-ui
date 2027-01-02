defmodule LanternUI.Components.DataTable do
  @moduledoc """
  `data_table/1` shows rows that people sort, search, filter, select and page through.
  `row_menu/1` is the menu at the end of a row. A short list that needs none of this is a
  `table`.

  The URL holds the state. Sorting, searching, filtering and paging patch `path` with
  [Flop](https://hexdocs.pm/flop) parameters, and your `handle_params/3` loads the rows. So a
  reload, the back button and a shared link show the same table.

  `meta` is the `Flop.Meta` that comes with the rows. Without Flop, pass a map with the same
  keys: `flop` (a map with `page_size`, `order_by` and `order_directions`), `params` (the
  query, with string keys), `current_page`, `total_pages`, `page_size` and `total_count`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Badge
  alias LanternUI.Components.Button
  alias LanternUI.Components.Checkbox
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.EmptyState
  alias LanternUI.Components.FilterBar
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Pagination
  alias LanternUI.Components.Popover
  alias LanternUI.Components.Select
  alias LanternUI.Components.Skeleton
  alias LanternUI.Components.Stat
  alias LanternUI.Components.Table
  alias LanternUI.Components.Tabs
  alias LanternUI.Shared
  alias Phoenix.LiveView.{JS, LiveStream}

  # What decides how a row is marked.
  @mark_sources [
    :row_id,
    :selected_ids,
    :all_matching?,
    :excluded_ids,
    :current_id,
    :row_selectable,
    :row_arrived
  ]

  @doc """
  Shows one page of rows, with the controls that the slots and attributes ask for.

      <.data_table
        id="orders"
        rows={@orders}
        meta={@meta}
        path={~p"/orders"}
        search_field={:customer}
        row_navigate={&~p"/orders/\#{&1.id}"}
      >
        <:filter field={:status} label="Status" options={~w(paid shipped)} />
        <:col :let={order} label="Customer" field={:customer} sortable>{order.customer}</:col>
        <:col :let={order} label="Total" field={:total} sortable numeric>{order.total}</:col>
        <:empty>No orders yet.</:empty>
      </.data_table>

  A `:bulk_action` adds checkboxes. The server keeps the selection and handles the events
  `toggle_select`, `select_all_page`, `select_all_matching`, `clear_selection` and the event of
  each action. Each comes with the id of the table as `table`, and `toggle_select` with the
  row's `id`. A Shift-click sends one `toggle_select` for each row that changes.

      <.data_table id="users" rows={@users} meta={@meta} path={~p"/users"} selected_ids={@selected}>
        <:col :let={user} label="Email">{user.email}</:col>
        <:bulk_action label="Delete" icon="trash" color="danger" event="delete" />
      </.data_table>

  `rows` can be a stream. `meta.total_count` then says whether the table is empty. LiveView
  does not render the rows of a stream again, so insert a row again when its selection changes:

      <.data_table id="log" rows={@streams.entries} meta={@meta} path={~p"/log"}>
        <:col :let={entry} label="Event">{entry.event}</:col>
      </.data_table>

  `:card` and `:list_item` show the same rows as cards or as a plain list. With two layouts
  the toolbar has a switch, and the choice is `view` in the query:

      <.data_table id="files" rows={@files} meta={@meta} path={~p"/files"} active_view={@view}>
        <:col :let={file} label="Name">{file.name}</:col>
        <:card :let={file}>{file.name}</:card>
      </.data_table>

  The first column names its row: it holds the link, the arrow of `row_depth` and the `:stacked`
  line, and always shows. `main` gives that to another one. With `column_settings` a column can
  start `hidden`, until people ask for it:

      <.data_table id="files" rows={@files} meta={@meta} path={~p"/files"} column_settings>
        <:col :let={file} label="Number">{file.number}</:col>
        <:col :let={file} label="Name" main>{file.name}</:col>
        <:col :let={file} label="Checksum" hidden>{file.checksum}</:col>
      </.data_table>

  On a phone a row is a block: the first column on top, then the others, one after another. A
  `numeric` one has its label before it there. The titles that sort stay above the rows, on two
  lines when they need them. Choose what shows yourself with `hide_below` on the
  columns, or with `:stacked`, and the rows stay lines.

  With `row_depth` rows open and close the rows below them. Give the rows in their order, each
  one after its parent. All of them are on the page, so opening is instant, and the browser
  remembers it, like the columns. `:stacked` is a second line under the main cell, for a narrow
  table without its other columns:

      <.data_table
        id="tasks"
        rows={@tasks}
        meta={@meta}
        path={~p"/tasks"}
        row_depth={& &1.depth}
        row_navigate={&~p"/tasks/\#{&1.id}"}
        column_settings
        data-lantern-list-nav="page"
      >
        <:col :let={task} label="Title" truncate>{task.title}</:col>
        <:col :let={task} label="Status" hide_below="sm">{task.status}</:col>
        <:stacked :let={task}>{task.status}</:stacked>
      </.data_table>

  For a table that is the page: `filter_picker` applies a filter at one press and gives the active
  ones a line of their own, `:second_line` says more about each row, `:board` is another view under
  the same controls, and `loading` and `empty_rows` keep the shape of the table without its rows:

      <.data_table
        id="work"
        rows={@tasks}
        meta={@meta}
        path={~p"/work"}
        active_view={@view}
        loading={@loading}
        empty_rows
        filter_picker
        count_label={{"1 task", "%{count} tasks"}}
        flush
      >
        <:filter field={:status} label="Status" options={~w(open done)} multiple />
        <:filter_footer>
          <.switch id="two" name="two" checked={@two} label="Two lines in each row" size="sm" phx-click="two" />
        </:filter_footer>
        <:col :let={task} label="Title" truncate>{task.title}</:col>
        <:second_line :let={task} :if={@two}>{task.summary}</:second_line>
        <:board>
          <.board :let={b} id="work-board" label="Work" on_drop="move" flush>
            <.board_column board={b} key="open" title="Open" />
          </.board>
        </:board>
        <:empty><.empty_state title="Plan your first task" /></:empty>
      </.data_table>

  `data-lantern-list-nav="page"` adds the keys: J and K go through the rows, Enter opens one, and
  the right and left arrows open and close the rows below it.
  """
  attr(:id, :string, required: true, doc: "Id of the table. Its parts build theirs from it.")
  attr(:rows, :any, default: [], doc: "The rows of this page: a list or a stream.")

  attr(:group, :list,
    default: nil,
    doc:
      "Rows in labelled bands, instead of `rows`: `[{\"Pinned\", @pinned}, {\"Others\", @others}]`. " <>
        "Empty bands are left out, and one band alone has no label."
  )

  attr(:label_lone_group, :boolean,
    default: false,
    doc:
      "One band alone has its label too: on this page all rows are in it, on the next they are not."
  )

  attr(:meta, :map, required: true, doc: "The `Flop.Meta` of the rows, or a map like it.")
  attr(:path, :string, required: true, doc: "Path that sorting, filtering and paging patch.")

  attr(:loading, :any,
    default: nil,
    doc:
      "The rows are on their way: how many to hold a place for, or `true`. The titles and the toolbar stay."
  )

  attr(:empty_rows, :boolean,
    default: false,
    doc:
      "Faded rows above `:empty` that show what will come. Not when a search or a filter finds nothing."
  )

  attr(:row_id, :any, default: nil, doc: "Function from a row to its id. Default: `& &1.id`.")

  attr(:row_navigate, :any,
    default: nil,
    doc:
      "Function from a row to a path. The whole row is a link, and controls in it keep their own click."
  )

  attr(:row_patch, :any, default: nil, doc: "Like `row_navigate`, but patches this LiveView.")

  attr(:row_click, :any,
    default: nil,
    doc: "Function from a row to a `JS` command, run on click and Enter, for rows without a link."
  )

  attr(:row_arrived, :any,
    default: nil,
    doc:
      "Function from a row to whether it was just added: a short tint and a check in the table."
  )

  attr(:row_toggle, :any,
    default: nil,
    doc:
      "Function from a row to a `JS` command that opens and closes its `:row_detail`. A row gets no " <>
        "arrow where it returns `nil`. Leave it out when a button of your own opens the row, and " <>
        "give that button `aria-expanded`."
  )

  attr(:row_expanded, :any,
    default: nil,
    doc: "Function from a row to whether its `:row_detail` is open."
  )

  attr(:row_depth, :any,
    default: nil,
    doc: "Function from a row to its level: 0, or 1 for a row below another. Not in a stream."
  )

  attr(:row_indent, :any,
    default: nil,
    doc:
      "Like `row_depth`, for rows that all stay in view: it moves them in, without an arrow that " <>
        "folds them."
  )

  attr(:row_open, :any,
    default: nil,
    doc: "Function from a row to whether the rows below it show at first. Default: they do not."
  )

  attr(:current_id, :any,
    default: nil,
    doc: "Id of the row that the page is about. It is marked, apart from the selection."
  )

  attr(:show_checkboxes, :boolean,
    default: nil,
    doc: "Checkboxes to select rows, in every layout. Default: when there is a `:bulk_action`."
  )

  attr(:row_selectable, :any,
    default: nil,
    doc: "Function from a row to whether it has a checkbox. Default: every row has one."
  )

  attr(:selectable_count, :integer,
    default: nil,
    doc:
      "How many results people can select. Without it, a table with `row_selectable` has no button for all."
  )

  attr(:selected_ids, :any, default: [], doc: "Ids of the selected rows, a `MapSet` or a list.")

  attr(:all_matching?, :boolean,
    default: false,
    doc: "Every result is selected, on all pages, except `excluded_ids`."
  )

  attr(:excluded_ids, :any, default: [], doc: "Ids left out of `all_matching?`.")

  attr(:selection_label, :string,
    default: nil,
    doc: "Text of the selection bar, with `%{count}`. Without it: `%{count} selected`."
  )

  attr(:select_all_label, :string,
    default: nil,
    doc:
      "Text of the button that selects every result, with `%{count}`. Without it: `Select all %{count}`."
  )

  attr(:clear_label, :string,
    default: nil,
    doc: "Text of the button that selects nothing. Without it: `Clear`."
  )

  attr(:target, :any,
    default: nil,
    doc: "`phx-target` of the selection, bulk and placeholder events."
  )

  attr(:title, :string,
    default: nil,
    doc:
      "Heading of the table, on a page with more than the table. The title of the page is in `page_shell/1`."
  )

  attr(:description, :string, default: nil, doc: "One line under the title.")
  attr(:search_field, :atom, default: nil, doc: "Adds a search box that filters on this field.")
  attr(:search_op, :string, default: "ilike", doc: "Flop operator of the search.")

  attr(:search_placeholder, :string,
    default: nil,
    doc: "Placeholder and name of the box. Without it: `Search…`."
  )

  attr(:filters_label, :string,
    default: nil,
    doc: "Text of the filter button. Without it: `Filters`."
  )

  attr(:filters_variant, :string,
    default: "ghost",
    values: ~w(ghost outline),
    doc:
      "Look of the filter button of `filter_picker`. `outline` puts a line around it, as `Columns` has."
  )

  attr(:quick_filters_label, :string,
    default: nil,
    doc: "Name of the `:tab` row for screen readers. Without it: `Quick filters`."
  )

  attr(:quick_filters_scroll, :boolean,
    default: false,
    doc:
      "Quick filters that do not fit beside the search scroll sideways. Without it the search goes " <>
        "to the next line."
  )

  attr(:active_filters_label, :string,
    default: nil,
    doc: "Name of the row of applied filters for screen readers. Without it: `Active filters`."
  )

  attr(:filter_picker, :boolean,
    default: false,
    doc:
      "One press applies a filter, from a list with a search, as in `filter_bar`. What is on has its own line, with `Clear all`. Every `:filter` needs `options`."
  )

  attr(:column_settings, :boolean,
    default: false,
    doc: "Adds a button to show and hide every column but the main one. The browser remembers it."
  )

  attr(:active_view, :string,
    default: nil,
    doc:
      "Layout to show: `table`, `list`, `cards` or `board`. Default: the first one that has a slot."
  )

  attr(:views, :list, default: nil, doc: "Layouts to offer. Default: every one that has a slot.")

  attr(:card_layout, :string,
    default: "row",
    values: ~w(row tile),
    doc:
      "`tile` puts the checkbox and the row actions on top of the card, for cards with a picture."
  )

  attr(:density, :string,
    default: "comfortable",
    values: ~w(compact comfortable),
    doc: "Height of the rows."
  )

  attr(:align, :string,
    default: "center",
    values: ~w(center top),
    doc:
      "`top` puts every cell at the top of its row, so that words, badges and small controls are on its first line."
  )

  attr(:pagination, :boolean,
    default: true,
    doc: "The bar with the number of results, the page size and the pages."
  )

  attr(:count_label, :any,
    default: nil,
    doc:
      "Text of the number of results, such as `{\"1 order\", \"%{count} orders\"}`. Without it: `%{count} results`."
  )

  attr(:page_size_options, :list, default: [10, 25, 50, 100], doc: "Page sizes to choose from.")

  attr(:flush, :boolean,
    default: false,
    doc: "No border and no side padding, for a table that is the page."
  )

  attr(:simple_phone, :boolean,
    default: false,
    doc:
      "On a phone no checkboxes and no Columns button, and controls that are 44px high. The menu of a row stays."
  )

  attr(:fill, :boolean,
    default: false,
    doc: "Fills the height of a flex column, and only the rows scroll."
  )

  attr(:expandable, :boolean,
    default: false,
    doc: "Adds a button, and Shift+E, that give the table the whole window (`expand=1`)."
  )

  attr(:expanded, :boolean, default: false, doc: "The query has `expand=1`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the outer element.")

  slot :col, doc: "A column. Its content is one cell, and `:let` is the row." do
    attr(:label, :string, doc: "Text of the header.")
    attr(:field, :atom, doc: "Field to sort by.")
    attr(:sortable, :boolean, doc: "The header sorts by `field`.")
    attr(:numeric, :boolean, doc: "Lines up numbers on the right.")

    attr(:truncate, :boolean,
      doc: "One line, cut off at the end. The column takes the width left, and several share it."
    )

    attr(:main, :boolean,
      doc: "The column that names the row, with its link and arrow. Default: the first."
    )

    attr(:hidden, :boolean, doc: "Not shown until people tick it. Needs `column_settings`.")

    attr(:hide_below, :string,
      doc:
        "Hides the column when the table is narrower than `sm` (40rem), `md` (48) or `lg` (64)."
    )

    attr(:class, :any, doc: "Extra classes for the header.")
    attr(:td_class, :any, doc: "Extra classes for the cells.")
  end

  slot(:row_action, doc: "The end of each row, usually a `row_menu`. `:let` is the row.")

  slot(:second_line,
    doc:
      "A quiet line under the main cell, at every width. With `:if` a switch can turn it off. `:let` is the row."
  )

  slot(:stacked,
    doc: "A line under the main cell when the table is narrower than 40rem. `:let` is the row."
  )

  slot(:row_detail, doc: "Full width under a row that `row_expanded` opens. Not in a stream.")
  slot(:card, doc: "A row as a card. `:let` is the row.")
  slot(:list_item, doc: "A row as a line of a plain list. `:let` is the row.")

  slot(:board,
    doc:
      "Another view of the same results, such as a `board/1`. You load and draw it, so it has no pages and no selection."
  )

  slot(:empty, doc: "Shown when there are no rows.")

  slot :bulk_action, doc: "A button for the selected rows." do
    attr(:label, :string, doc: "Text.")
    attr(:event, :string, doc: "`phx-click` event.")
    attr(:icon, :string, doc: "Icon before the text.")
    attr(:color, :string, doc: "Color of the button, such as `danger`.")
  end

  slot :tab,
    doc: "A set of filters, one click away. The search and filters on other fields stay." do
    attr(:label, :string, doc: "Text.")
    attr(:count, :integer, doc: "Number of results.")

    attr(:filters, :list,
      doc: ~S|Its filters: `[%{field: "status", value: "paid"}]`. Without any it shows every row.|
    )
  end

  slot :filter, doc: "A field in the filter panel." do
    attr(:field, :atom, doc: "Field to filter on.")
    attr(:label, :string, doc: "Name of the field.")

    attr(:type, :atom,
      doc: "`:select` (default), `:text`, `:range` for numbers or `:date_range` for a date field."
    )

    attr(:op, :string, doc: "Flop operator. Default: `==`, or `ilike` for text.")

    attr(:options, :list,
      doc:
        "Choices of a select: values or `{label, value}`. With `filter_picker` also `%{label: _, value: _, count: _}`."
    )

    attr(:prompt, :string, doc: "Text of a select without a choice.")
    attr(:placeholder, :string, doc: "Placeholder of a text field.")
    attr(:multiple, :boolean, doc: "Several choices (operator `in`).")
    attr(:searchable, :boolean, doc: "A search box in the choices.")
  end

  slot :filter_icon,
    doc: "In front of the choices of one filter, with `filter_picker`. `:let` is the choice." do
    attr(:field, :atom, required: true, doc: "The filter.")
  end

  slot(:filter_footer, doc: "At the foot of the filter panel, for a switch such as two lines.")
  slot(:toolbar, doc: "More controls in the toolbar.")
  slot(:header_action, doc: "Buttons next to the title.")
  slot(:overview, doc: "Content above the table that people can fold away.")

  slot :stat, doc: "A number in the overview." do
    attr(:label, :string, doc: "What it counts.")
    attr(:value, :any, doc: "The number. The content of the slot replaces it.")
    attr(:icon, :string, doc: "Icon next to the label.")
    attr(:description, :string, doc: "One line under the number.")
    attr(:href, :string, doc: "Makes it a link.")
    attr(:class, :any, doc: "Extra classes.")
  end

  slot(:first_rows,
    doc:
      "`tr`s of your own above the rows of the table, such as `upload_rows`. In place of `:empty`, " <>
        "so give it an `:if`. Not in other views."
  )

  slot :placeholder, doc: "A last row that adds one, as in `table_placeholder_row`." do
    attr(:label, :string, required: true, doc: "Text.")
    attr(:event, :string, doc: "`phx-click` event.")
    attr(:kbd, :string, doc: "Shortcut shown after the text. It does not bind the key.")
    attr(:icon, :string, doc: "Icon before the text. Default: `plus`.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Change the URL of this LiveView.")
    attr(:href, :string, doc: "Load a page, here or on another site.")
  end

  def data_table(assigns) do
    assigns =
      assigns
      |> Shared.put_defaults(__MODULE__, :data_table)
      |> derive(:layouts, [:views, :list_item, :card, :col, :board], &layouts/1)
      |> derive(:view, [:active_view, :layouts], &view/1)
      |> derive(:main, [:col, :column_settings], &main/1)
      |> derive(:bands, [:rows, :group, :label_lone_group | @mark_sources], &bands/1)
      # Never marked as changed: only the rows of a stream read it, and each is rendered once.
      |> then(&Map.put(&1, :marks, stream?(&1) && Map.take(&1, @mark_sources)))
      |> derive(:waiting, [:loading], &waiting/1)
      |> derive(:empty?, [:bands, :meta, :waiting, :view], &empty?/1)
      |> derive(:params, [:meta, :layouts, :view, :expandable, :expanded], &params/1)
      |> derive(:faded?, [:empty?, :empty_rows, :params], &faded?/1)
      |> derive(:places, [:faded?, :waiting], &places/1)
      |> derive(:active_tab, [:meta, :tab, :search_field, :search_op], &active_tab/1)
      |> derive(:chips, [:meta, :filter, :tab, :search_field, :search_op], &chips/1)
      |> derive(:checkboxes?, [:show_checkboxes, :bulk_action], &checkboxes?/1)
      |> derive(:selectable, [:meta, :selectable_count], &(&1.selectable_count || total(&1.meta)))
      |> derive(:selected, [:selectable | @mark_sources], &selected_count/1)

    ~H"""
    <div
      id={@id}
      class={
        Class.merge([
          "lui-datatable",
          @fill && "lui-datatable-fill",
          @flush && "lui-datatable-flush",
          @expandable && @expanded && "lui-datatable-expanded",
          @class
        ])
      }
      data-view={@view}
      data-density={@density}
      data-simple-phone={@simple_phone}
      aria-busy={@waiting > 0 && "true"}
      phx-hook={(@checkboxes? || (@row_click && !@row_navigate && !@row_patch)) && "LanternRowClick"}
      {@rest}
    >
      {header(assigns)}
      {overview(assigns)}
      {if toolbar?(assigns), do: toolbar(assigns)}
      {body(assigns)}
      <div
        :if={
          @empty? &&
            (@view != "table" || (@first_rows == [] && (@empty != [] || @placeholder == [])))
        }
        class="lui-dt-empty"
      >
        {render_slot(@empty)}
        <EmptyState.empty_state :if={@empty == []} icon="inbox" title="Nothing here yet" />
      </div>
      {selection_bar(assigns)}
      <%!-- Also on a single page: the number of results says that nothing is missing. --%>
      <Pagination.pagination
        :if={@pagination && !@empty? && @view != "board" && (@waiting == 0 || total(@meta) > 0)}
        id={"#{@id}-pagination"}
        meta={@meta}
        count_label={@count_label}
        patch_fn={&page_url(@path, @params, @meta, &1)}
        page_size_options={@page_size_options}
        class="lui-dt-pagination"
      />
    </div>
    """
  end

  # ── Above the rows ────────────────────────────────────────────────────────

  defp overview(assigns) do
    ~H"""
    <section
      :if={@overview != [] || @stat != []}
      id={"#{@id}-overview"}
      class="lui-dt-overview"
      hidden={@expandable && @expanded}
      phx-hook="LanternCollapse"
    >
      <button
        type="button"
        class="lui-dt-overview-head"
        data-part="collapse-toggle"
        aria-expanded="true"
        aria-controls={"#{@id}-overview-body"}
      >
        <span>{Shared.translate("Overview")}</span>
        <Icon.icon name="chevron-down" class="lui-dt-overview-chev" />
      </button>
      <div id={"#{@id}-overview-body"} class="lui-dt-overview-body" data-part="collapse-body">
        {render_slot(@overview)}
        <div :if={@stat != []} class="lui-dt-stats">
          <Stat.stat_card
            :for={stat <- @stat}
            label={stat[:label]}
            value={if stat[:inner_block], do: render_slot(stat), else: stat[:value]}
            icon={stat[:icon]}
            description={stat[:description]}
            navigate={stat[:href]}
            class={stat[:class]}
          />
        </div>
      </div>
    </section>
    """
  end

  defp header(assigns) do
    ~H"""
    <div :if={@title || @header_action != []} class="lui-dt-header">
      <div :if={@title} class="lui-dt-titles">
        <h2 class="lui-dt-title">{@title}</h2>
        <p :if={@description} class="lui-dt-subtitle">{@description}</p>
      </div>
      <div class="lui-dt-header-actions">{render_slot(@header_action)}</div>
    </div>
    """
  end

  defp toolbar?(assigns) do
    Enum.any?([:tab, :toolbar, :filter, :chips], &(assigns[&1] != [])) or
      !!(assigns.search_field || assigns.expandable) or length(assigns.layouts) > 1 or
      columns?(assigns) or sort_select?(assigns)
  end

  defp columns?(assigns),
    do: !!assigns.column_settings and assigns.view == "table" and length(assigns.col) > 1

  # Only the table has headers to sort by.
  defp sort_select?(assigns),
    do: assigns.view in ~w(list cards) and Enum.any?(assigns.col, &sortable?/1)

  # The hook builds the URL of a search or a filter from these data attributes. `form=""` keeps
  # the controls out of a form around the table: Enter would submit it.
  defp toolbar(assigns) do
    ~H"""
    <div
      id={"#{@id}-chrome"}
      class="lui-dt-chromerow"
      phx-hook="LanternTableChrome"
      data-path={@path}
      data-table-id={@id}
      data-expandable={@expandable && "true"}
      data-expanded={@expandable && @expanded && "true"}
      data-params={Jason.encode!(Map.drop(@params, ["filters", "page"]))}
      data-keep-filters={Jason.encode!(kept_filters(@params, @search_field, @search_op, @filter))}
    >
      <div :if={@tab != []} class="lui-dt-quickfilters" data-scroll={@quick_filters_scroll}>
        <Tabs.tabs_list
          id={"#{@id}-tabs"}
          active_tab={@active_tab}
          role="radiogroup"
          aria-label={@quick_filters_label || Shared.translate("Quick filters")}
        >
          <:tab
            :for={{tab, i} <- Enum.with_index(@tab)}
            name={"tab-#{i}"}
            patch={tab_url(@path, @params, @tab, tab, @search_field, @search_op)}
          >
            {tab[:label]}
            <Badge.badge
              :if={tab[:count] && not (@active_tab == "tab-#{i}" and tab[:count] == total(@meta))}
              size="sm"
              color="neutral"
            >
              {tab[:count]}
            </Badge.badge>
          </:tab>
        </Tabs.tabs_list>
      </div>

      <.active_filters
        :if={@chips != [] && !@filter_picker}
        chips={@chips}
        own_line={@filter_picker}
        label={@active_filters_label}
        path={@path}
        params={@params}
      />

      <div class="lui-dt-spacer"></div>
      <%!-- Beside many quick filters they go to the next line together. --%>
      <div class="lui-dt-tools">
        {render_slot(@toolbar)}
        {if sort_select?(assigns), do: sort_select(assigns)}

        <div :if={@search_field} class="lui-dt-search">
          <Icon.icon name="magnifying-glass" />
          <input
            type="text"
            placeholder={@search_placeholder || Shared.translate("Search…")}
            value={search_value(@params, @search_field, @search_op)}
            form=""
            data-part="search"
            data-field={@search_field}
            data-op={@search_op}
            aria-label={@search_placeholder || Shared.translate("Search…")}
          />
        </div>

        {if @filter != [], do: if(@filter_picker, do: picker(assigns), else: filters(assigns))}

        <Tabs.tabs_list
          :if={length(@layouts) > 1}
          id={"#{@id}-layout"}
          active_tab={@view}
          role="radiogroup"
          aria-label={Shared.translate("Layout")}
          class={["lui-dt-layout", @layouts == ["table", "board"] && "lui-dt-layout-icon"]}
        >
          <:tab
            :for={layout <- @layouts}
            name={layout}
            patch={url(@path, Map.put(@params, "view", layout))}
          >
            <%!-- A theme may show the marks and keep the words for screen readers. --%>
            <Icon.icon
              :if={@layouts == ["table", "board"]}
              name={if layout == "table", do: "list-bullet", else: "squares-2x2"}
            />
            <span>{Shared.translate(if layout == "cards", do: "Grid", else: String.capitalize(layout))}</span>
          </:tab>
        </Tabs.tabs_list>

        {if columns?(assigns), do: columns(assigns)}

        <Button.button
          :if={@expandable}
          size="icon"
          variant="ghost"
          label={Shared.translate(if @expanded, do: "Exit expand", else: "Expand table")}
          kbd={if @expanded, do: "Esc", else: "⇧E"}
          patch={expand_url(@path, @params, @expanded)}
          data-part="expand"
        >
          <Icon.icon name={if @expanded, do: "arrows-pointing-in", else: "arrows-pointing-out"} />
        </Button.button>
      </div>
      <.active_filters
        :if={@chips != [] && @filter_picker}
        chips={@chips}
        own_line={@filter_picker}
        label={@active_filters_label}
        path={@path}
        params={@params}
      />
    </div>
    """
  end

  # A component, not a call with all assigns: a change of the rows then sends nothing of it.
  defp active_filters(assigns) do
    ~H"""
    <div
      class="lui-dt-chips"
      data-own-line={@own_line}
      role="group"
      aria-label={@label || Shared.translate("Active filters")}
    >
      <.link
        :for={chip <- @chips}
        patch={chip_url(@path, @params, [chip.index])}
        class="lui-dt-chip"
        aria-label={"Remove filter: #{chip.text}"}
      >
        <span>{chip.text}</span>
        <Icon.icon name="x-mark" />
      </.link>
      <Button.button
        :if={@own_line}
        size="sm"
        variant="ghost"
        patch={chip_url(@path, @params, Enum.map(@chips, & &1.index))}
        data-part="clear-filters"
      >
        {Shared.translate("Clear all")}
      </Button.button>
    </div>
    """
  end

  # The filters of `filter_bar`, where every option is a patch.
  defp picker(assigns) do
    assigns =
      assigns
      |> derive(:choices, [:filter, :params, :search_field, :search_op], &choices/1)
      |> derive(:pick, [:choices, :path], &pick/1)

    ~H"""
    <FilterBar.filter_bar
      id={"#{@id}-filters"}
      class="lui-dt-picker"
      on_change={@pick}
      label={@filters_label}
      variant={@filters_variant}
      chips={false}
    >
      <:filter
        :for={choice <- @choices}
        key={choice.key}
        label={choice.label}
        options={choice.options}
        value={choice.value}
        multiple={choice.multiple}
      />
      <:icon :let={option} :for={icon <- @filter_icon} key={to_string(icon.field)}>
        {render_slot(icon, option)}
      </:icon>
      <:footer :if={@filter_footer != []}>{render_slot(@filter_footer)}</:footer>
    </FilterBar.filter_bar>
    """
  end

  defp choices(%{filter: filters, params: params, search_field: field, search_op: search_op}) do
    for filter <- filters do
      if filter[:type] not in [nil, :select],
        do:
          raise(
            ArgumentError,
            "filter_picker: #{inspect(filter.field)} needs options, not a type"
          )

      op = if filter[:multiple], do: "in", else: to_string(filter[:op] || "==")
      key = to_string(filter.field)
      mine? = &(&1["field"] == key and !search?(&1, field, search_op))

      %{
        key: key,
        label: name(filter),
        options: filter[:options] || [],
        multiple: filter[:multiple] || false,
        op: op,
        value:
          for(
            f <- filters_in(params),
            mine?.(f),
            op(f) == op,
            v <- List.wrap(f["value"]),
            do: to_string(v)
          ),
        others: Enum.reject(filters_in(params), mine?)
      }
    end
  end

  # What is on goes off, and with one choice the new one takes its place.
  defp pick(%{choices: choices, path: path, params: params}) do
    choices = Map.new(choices, &{&1.key, &1})

    fn key, value ->
      choice = choices[key]

      left =
        cond do
          value in choice.value -> List.delete(choice.value, value)
          choice.multiple -> choice.value ++ [value]
          true -> [value]
        end

      filter = %{
        "field" => key,
        "op" => choice.op,
        "value" => if(choice.multiple, do: left, else: List.first(left))
      }

      JS.patch(
        url(path, put_filters(params, choice.others ++ if(left == [], do: [], else: [filter])))
      )
    end
  end

  defp sort_select(assigns) do
    assigns =
      assigns
      |> derive(:sortable, [:col], &Enum.filter(&1.col, fn col -> sortable?(col) end))
      |> derive(:sorted, [:sortable, :params, :meta], &sorted/1)

    ~H"""
    <div class="lui-dt-sort">
      <label for={"#{@id}-sort"}>{Shared.translate("Sort")}</label>
      <div class="lui-select-native-wrap">
        <select id={"#{@id}-sort"} class="lui-select-native" form="" data-part="sort">
          <option :if={!@sorted} value="" selected disabled>
            {Shared.translate("Choose field")}
          </option>
          <option
            :for={col <- @sortable}
            value={col.field}
            selected={col == @sorted}
            data-sort-path={sort_url(@path, @params, @meta, col.field)}
          >
            {col[:label] || col.field}
          </option>
        </select>
        <Icon.icon name="chevron-up-down" class="lui-select-caret" />
      </div>
      <Button.button
        :if={@sorted}
        size="icon"
        variant="ghost"
        patch={sort_url(@path, @params, @meta, @sorted.field)}
        label={
          if sort(@params, @meta, @sorted.field) == "ascending",
            do: Shared.translate("Sort descending"),
            else: Shared.translate("Sort ascending")
        }
      >
        {Shared.sort_arrow(sort(@params, @meta, @sorted.field))}
      </Button.button>
    </div>
    """
  end

  defp sorted(%{sortable: columns, params: params, meta: meta}) do
    {by, _directions} = order(params, meta)
    Enum.find(columns, &(by == [to_string(&1.field)]))
  end

  # Fields first, then the chosen one, and nothing changes until Apply. The panel is the
  # reader's draft: a server patch leaves it alone, and new filters give it a new id.
  defp filters(assigns) do
    assigns =
      assigns
      |> derive(:one?, [:filter], &match?([_], &1.filter))
      |> derive(:applied, [:params, :search_field, :search_op], &applied/1)
      |> derive(:draft, [:applied, :filter], &draft/1)

    ~H"""
    <Popover.popover
      id={"#{@id}-filters"}
      class="lui-dt-filterpanel"
      container_class="lui-dt-filters"
      placement="bottom-end"
    >
      <Button.button type="button">
        <Icon.icon name="funnel" /> {@filters_label || Shared.translate("Filters")}
      </Button.button>
      <:content>
        <div id={"#{@id}-filters-#{@draft}"} class="lui-dt-filterpanel-inner" phx-update="ignore">
          <div class="lui-dt-addfilter" hidden={@one?}>
            <input
              :if={length(@filter) > 7}
              type="search"
              class="lui-dt-filtertext"
              placeholder={Shared.translate("Search fields…")}
              aria-label={Shared.translate("Search fields")}
              form=""
              data-part="filter-search"
            />
            <button
              :for={filter <- @filter}
              type="button"
              class="lui-dropdown-item"
              data-part="add-filter"
              data-field={filter.field}
            >
              {name(filter)}
            </button>
          </div>
          <div
            :for={filter <- @filter}
            class="lui-dt-filterrow"
            data-filter-editor={filter.field}
            hidden={!@one?}
          >
            <.filter
              id={"#{@id}-filter-#{filter.field}"}
              filter={filter}
              type={filter[:type] || :select}
              params={@applied}
            />
          </div>
          <Button.button
            type="button"
            variant="solid"
            data-part="apply-filters"
            hidden={!@one?}
          >
            {Shared.translate("Apply filter")}
          </Button.button>
        </div>
        <div :if={@filter_footer != []} class="lui-filter-bar-footer">
          {render_slot(@filter_footer)}
        </div>
      </:content>
    </Popover.popover>
    """
  end

  defp applied(%{params: params, search_field: field, search_op: op}),
    do: %{"filters" => Enum.reject(filters_in(params), &search?(&1, field, op))}

  defp draft(%{applied: applied, filter: filters}),
    do: :erlang.phash2({applied, Enum.map(filters, &Map.drop(&1, [:inner_block, :__slot__]))})

  attr(:id, :string, required: true)
  attr(:filter, :map, required: true)
  attr(:type, :atom, required: true)
  attr(:params, :map, required: true)

  defp filter(%{type: type} = assigns) when type in [:range, :date_range] do
    {input, from, to} =
      if type == :range, do: {"number", "Min", "Max"}, else: {"date", "From", "To"}

    assigns =
      assign(assigns,
        input: input,
        ends: [{">=", Shared.translate(from)}, {"<=", Shared.translate(to)}]
      )

    ~H"""
    <span class="lui-dt-filterlabel">{name(@filter)}</span>
    <div class="lui-dt-filterrange">
      <label :for={{op, text} <- @ends}>
        <span :if={@type == :date_range}>{text}</span>
        <input
          type={@input}
          class="lui-dt-filtertext"
          form=""
          data-part="filter"
          data-field={@filter.field}
          data-op={op}
          value={filter_value(@params, @filter.field, op)}
          placeholder={text}
          aria-label={"#{name(@filter)}, #{String.downcase(text)}"}
        />
      </label>
    </div>
    """
  end

  defp filter(%{type: :text} = assigns) do
    ~H"""
    <.filter_head
      id={@id}
      filter={@filter}
      params={@params}
      ops={[
        {@filter[:op] || "ilike", "contains"},
        {"==", "is"},
        {"not_ilike", "does not contain"}
      ]}
    />
    <input
      id={@id}
      type="text"
      class="lui-dt-filtertext"
      form=""
      data-part="filter"
      data-field={@filter.field}
      data-op={current_op(@params, @filter, "ilike")}
      value={filter_value(@params, @filter.field)}
      placeholder={@filter[:placeholder] || Shared.translate("Any")}
    />
    """
  end

  defp filter(%{filter: %{multiple: true}} = assigns), do: rich_filter(assigns)
  defp filter(%{filter: %{searchable: true}} = assigns), do: rich_filter(assigns)

  defp filter(assigns) do
    ~H"""
    <.filter_head
      id={@id}
      filter={@filter}
      params={@params}
      ops={[{@filter[:op] || "==", "is"}, {"!=", "is not"}]}
    />
    <Select.select
      native
      id={@id}
      size="sm"
      value={filter_value(@params, @filter.field)}
      options={@filter[:options] || []}
      prompt={@filter[:prompt] || Shared.translate("Any")}
      form=""
      data-part="filter"
      data-field={@filter.field}
      data-op={current_op(@params, @filter, "==")}
    />
    """
  end

  # A `select` with a list of its own keeps its value on the hidden `<select>` in it.
  defp rich_filter(assigns) do
    ~H"""
    <div
      data-part="filter-rich"
      data-field={@filter.field}
      data-op={if @filter[:multiple], do: "in", else: @filter[:op] || "=="}
    >
      <Select.select
        id={@id}
        name={"_dt_filter_#{@filter.field}"}
        label={name(@filter)}
        size="sm"
        value={
          if @filter[:multiple],
            do: filter_values(@params, @filter.field),
            else: filter_value(@params, @filter.field)
        }
        options={@filter[:options] || []}
        placeholder={@filter[:prompt] || Shared.translate("Any")}
        multiple={@filter[:multiple] || false}
        searchable={@filter[:searchable] || false}
        form=""
      />
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:filter, :map, required: true)
  attr(:params, :map, required: true)
  attr(:ops, :list, required: true)

  defp filter_head(assigns) do
    ~H"""
    <div class="lui-dt-filterhead">
      <label class="lui-dt-filterlabel" for={@id}>{name(@filter)}</label>
      <select
        class="lui-dt-operator"
        form=""
        data-part="filter-op"
        data-field={@filter.field}
        aria-label={Shared.translate("%{name}: how to compare", name: name(@filter))}
      >
        <option
          :for={{op, text} <- @ops}
          value={op}
          selected={op == current_op(@params, @filter, nil)}
        >
          {Shared.translate(text)}
        </option>
      </select>
    </div>
    """
  end

  # The place of the column that names the row.
  defp main(%{col: cols} = assigns) do
    main = Enum.find_index(cols, & &1[:main]) || 0

    for {%{hidden: true} = col, i} <- Enum.with_index(cols) do
      if i == main, do: raise(ArgumentError, "the main column #{inspect(col[:label])} is hidden")

      if !assigns.column_settings,
        do:
          raise(
            ArgumentError,
            "nothing shows the hidden column #{inspect(col[:label])}: set column_settings"
          )
    end

    main
  end

  # `data-cell` is the place of the column in a row, counted from 1. The main column stays: it
  # says which row this is, and holds its link.
  defp columns(assigns) do
    assigns =
      derive(assigns, :cells, [:col, :main, :row_toggle, :checkboxes?], fn assigns ->
        before = Enum.count([assigns.row_toggle, assigns.checkboxes?], & &1)
        assigns.col |> Enum.with_index(before + 1) |> List.delete_at(assigns.main)
      end)

    ~H"""
    <Popover.popover
      id={"#{@id}-columns"}
      class="lui-dt-filterpanel"
      container_class="lui-dt-columns"
      placement="bottom-end"
    >
      <Button.button type="button">
        <Icon.icon name="view-columns" /> {Shared.translate("Columns")}
      </Button.button>
      <:content>
        <div class="lui-dt-filterpanel-inner" role="group" aria-label={Shared.translate("Columns")}>
          <Checkbox.checkbox
            :for={{col, cell} <- @cells}
            checked={!col[:hidden]}
            label={col[:label] || Shared.translate("Column %{number}", number: cell)}
            form=""
            data-part="column-toggle"
            data-column={col[:field] || col[:label] || cell}
            data-cell={cell}
          />
        </div>
      </:content>
    </Popover.popover>
    """
  end

  # Under the rows, so that they stay in place when it comes. Rows that a filter hides are not
  # there to act on.
  defp selection_bar(assigns) do
    ~H"""
    <div :if={@selected > 0 && !@empty? && @view != "board"} class="lui-dt-bulkbar">
      <span class="lui-dt-bulkcount" role="status">{count(
        @selection_label,
        "%{count} selected",
        @selected
      )}</span>
      <button
        :if={!@all_matching? && @selected < @selectable && (!@row_selectable || @selectable_count)}
        type="button"
        class="lui-dt-selectall"
        phx-click="select_all_matching"
        phx-value-table={@id}
        phx-target={@target}
      >
        {count(@select_all_label, "Select all %{count}", @selectable)}
      </button>
      <Button.button
        type="button"
        size="sm"
        variant="ghost"
        phx-click="clear_selection"
        phx-value-table={@id}
        phx-target={@target}
      >
        {@clear_label || Shared.translate("Clear")}
      </Button.button>
      <div class="lui-dt-bulkactions">
        <Button.button
          :for={action <- @bulk_action}
          type="button"
          size="sm"
          variant={if action[:color] == "danger", do: "solid", else: "outline"}
          color={action[:color] || "primary"}
          phx-click={action[:event]}
          phx-value-table={@id}
          phx-target={@target}
        >
          <Icon.icon :if={action[:icon]} name={action[:icon]} /> {action[:label]}
        </Button.button>
      </div>
    </div>
    """
  end

  # ── The rows ──────────────────────────────────────────────────────────────
  # LiveView compares each `{at, row}` with the last one, and sends a row when it changed or when
  # an assign in it did. So a row reads the caller's attributes and `at`, which holds its marks.

  defp body(%{view: "board"} = assigns) do
    ~H"""
    <div class="lui-dt-board">{render_slot(@board)}</div>
    """
  end

  defp body(%{view: "cards"} = assigns) do
    ~H"""
    <div class="lui-dt-cards" data-card-layout={@card_layout} data-faded={@faded?}>
      <.place :for={i <- @places} class="lui-dt-card" i={i} />
      <div
        :for={{label, rows} <- @bands}
        hidden={@waiting > 0}
        id={@marks && "#{@id}-rows"}
        phx-update={@marks && "stream"}
        class="lui-dt-card-band"
        role="list"
        aria-label={label}
      >
        <div :if={label} class="lui-dt-band" role="presentation">{label}</div>
        {cards(assign(assigns, :entries, rows))}
      </div>
    </div>
    """
  end

  defp body(%{view: "list"} = assigns) do
    ~H"""
    <div :if={@places != []} class="lui-dt-list" data-faded={@faded?}>
      <.place :for={i <- @places} class="lui-dt-list-row" i={i} />
    </div>
    <div
      :for={{_label, rows} <- flat(@bands)}
      hidden={@waiting > 0}
      id={@marks && "#{@id}-rows"}
      phx-update={@marks && "stream"}
      class="lui-dt-list"
    >
      {list_rows(assign(assigns, :entries, rows))}
    </div>
    """
  end

  defp body(assigns) do
    assigns =
      assigns
      |> derive(:page, [:rows, :group, :selectable | @mark_sources], &page_selected/1)
      |> then(
        &cond do
          &1.row_depth -> assign(&1, :tree, tree(&1))
          &1.row_indent -> assign(&1, :tree, &1.row_indent)
          true -> Map.put(&1, :tree, nil)
        end
      )

    ~H"""
    <div
      class="lui-table-wrap"
      data-narrow={narrow(@col, @stacked)}
      data-align={@align}
      data-faded={@faded?}
      id={@row_depth && "#{@id}-tree"}
      phx-hook={@row_depth && "LanternRowTree"}
    >
      <table class="lui-table" role="table">
        <thead class="lui-thead" role="rowgroup">
          <tr role="row">
            <th :if={@row_toggle} class="lui-th lui-th-toggle" scope="col" role="columnheader">
              <span class="lui-sr-only">{Shared.translate("Details")}</span>
            </th>
            <th :if={@checkboxes?} class="lui-th lui-th-check" scope="col" role="columnheader">
              <input
                type="checkbox"
                class="lui-checkbox"
                form=""
                checked={@page == :all}
                data-some={@page == :some}
                phx-click="select_all_page"
                phx-value-table={@id}
                phx-target={@target}
                aria-label={Shared.translate("Select all on page")}
              />
            </th>
            <th
              :for={{col, sort, url} <- headers(@col, @path, @params, @meta)}
              class={Class.merge(["lui-th", col[:numeric] && "lui-th-num", col[:class]])}
              data-hide-below={col[:hide_below]}
              data-hidden={col[:hidden]}
              scope="col"
              role="columnheader"
              aria-sort={sort}
            >
              <.link :if={url} patch={url} class="lui-th-sort">
                {col[:label]}
                <span class="lui-th-sort-icon" aria-hidden="true">{Shared.sort_arrow(sort)}</span>
              </.link>
              {if !url, do: col[:label]}
            </th>
            <th :if={@row_action != []} class="lui-th lui-th-actions" scope="col" role="columnheader">
              <span class="lui-sr-only">{Shared.translate("Actions")}</span>
            </th>
          </tr>
        </thead>
        <tbody :if={@first_rows != []} class="lui-tbody" role="rowgroup">
          {render_slot(@first_rows)}
        </tbody>
        {if @places != [], do: place_rows(assigns)}
        <tbody
          :for={{label, rows} <- @bands}
          hidden={@waiting > 0}
          id={@marks && "#{@id}-rows"}
          phx-update={@marks && "stream"}
          class="lui-tbody"
          role="rowgroup"
          aria-label={label}
        >
          <tr :if={label} class="lui-dt-band" role="row">
            <th
              colspan={width(@col, @row_action, @row_toggle, @checkboxes?)}
              scope="rowgroup"
              role="rowheader"
            >
              {label}
            </th>
          </tr>
          {table_rows(assign(assigns, :entries, rows))}
        </tbody>
        <tbody :if={@placeholder != [] && @waiting == 0} class="lui-tbody" role="rowgroup">
          <Table.table_placeholder_row
            :for={row <- @placeholder}
            colspan={width(@col, @row_action, @row_toggle, @checkboxes?)}
            label={row.label}
            kbd={row[:kbd]}
            icon={row[:icon] || "plus"}
            navigate={row[:navigate]}
            patch={row[:patch]}
            href={row[:href]}
            phx-click={row[:event]}
            phx-value-table={@id}
            phx-target={@target}
          />
        </tbody>
      </table>
    </div>
    """
  end

  # The shape of rows that are not there. Only `td`s: a screen reader hears `aria-busy`.
  defp place_rows(assigns) do
    ~H"""
    <tbody class="lui-tbody lui-dt-places" aria-hidden="true">
      <tr :for={i <- @places} class="lui-tr">
        <td :if={@row_toggle} class="lui-td lui-td-toggle"></td>
        <td :if={@checkboxes?} class="lui-td lui-td-check"></td>
        <td
          :for={{col, j} <- Enum.with_index(@col)}
          class={["lui-td", col[:numeric] && "lui-td-num", col[:truncate] && "lui-td-truncate"]}
          data-main={j == @main}
          data-hide-below={col[:hide_below]}
          data-hidden={col[:hidden]}
        >
          <div>
            <Skeleton.skeleton variant="text" style={"width: #{bar(i, j)}"} />
            <Skeleton.skeleton
              :if={j == @main && @second_line != []}
              variant="text"
              style={"width: #{bar(i + 2, j)}"}
            />
          </div>
        </td>
        <td :if={@row_action != []} class="lui-td lui-td-actions"></td>
      </tr>
    </tbody>
    """
  end

  attr(:class, :string, required: true)
  attr(:i, :integer, required: true)

  defp place(assigns) do
    ~H"""
    <div class={[@class, "lui-dt-places"]} aria-hidden="true">
      <Skeleton.skeleton variant="text" style={"width: #{bar(@i, 0)}"} />
    </div>
    """
  end

  # Not all the same length, and the same at every render.
  defp bar(i, j), do: "#{45 + rem(i * 17 + j * 11, 40)}%"

  defp table_rows(assigns) do
    ~H"""
    <%= for {at, row} <- @entries do %>
      <tr
        id={is_binary(at) && at}
        class={[
          "lui-tr",
          mark(at, row, @marks).selected? && "lui-tr-selected",
          mark(at, row, @marks).arrived? && "lui-tr-arrived",
          linked?(row, @row_navigate, @row_patch, @row_click) && "lui-row-linked",
          mark(at, row, @marks).current? && "lui-row-current"
        ]}
        role="row"
        aria-current={mark(at, row, @marks).current? && "true"}
        data-row-click={command(row, @row_navigate, @row_patch, @row_click)}
        data-lantern-list-item={linked?(row, @row_navigate, @row_patch, @row_click)}
        data-depth={@tree && node(row, @tree, @row_id).depth}
        data-row={@tree && id(row, @row_id)}
        hidden={@tree && node(row, @tree, @row_id).hidden?}
        tabindex={tabindex(row, @row_navigate, @row_patch, @row_click)}
      >
        <td :if={@row_toggle} class="lui-td lui-td-toggle" role="cell">
          <button
            :if={@row_toggle.(row)}
            type="button"
            class="lui-dt-row-toggle"
            phx-click={@row_toggle.(row)}
            aria-expanded={to_string(!!call(@row_expanded, row))}
            aria-controls={call(@row_expanded, row) && "#{@id}-row-#{id(row, @row_id)}-detail"}
            aria-label={Shared.translate("Details")}
          >
            <Icon.icon name={if call(@row_expanded, row), do: "chevron-down", else: "chevron-right"} />
          </button>
        </td>
        <td :if={@checkboxes?} class="lui-td lui-td-check" role="cell">
          <.row_check
            :if={mark(at, row, @marks).selectable?}
            checked={mark(at, row, @marks).selected?}
            row={id(row, @row_id)}
            table={@id}
            target={@target}
          />
        </td>
        <td
          :for={{col, i} <- Enum.with_index(@col)}
          id={
            i == @main && !@tree && (@checkboxes? || link(row, @row_navigate, @row_patch)) &&
              "#{@id}-row-#{id(row, @row_id)}-main"
          }
          class={[
            "lui-td",
            col[:numeric] && "lui-td-num",
            col[:truncate] && "lui-td-truncate",
            col[:td_class]
          ]}
          role="cell"
          data-main={i == @main}
          data-label={col[:numeric] && col[:label]}
          data-hide-below={col[:hide_below]}
          data-hidden={col[:hidden]}
        >
          {if !col[:truncate] && !(i == @main && @tree), do: render_slot(col, row)}
          <div :if={col[:truncate] && !(i == @main && @tree)}>{render_slot(col, row)}</div>
          <.tree_cell
            :if={i == @main && @tree}
            id={"#{@id}-row-#{id(row, @row_id)}-main"}
            node={node(row, @tree, @row_id)}
          >
            {render_slot(col, row)}
            <.more_lines second={@second_line} stacked={@stacked} row={row} />
          </.tree_cell>
          <.more_lines :if={i == @main && !@tree} second={@second_line} stacked={@stacked} row={row} /><.row_link
            :if={i == @main && link(row, @row_navigate, @row_patch)}
            navigate={call(@row_navigate, row)}
            patch={call(@row_patch, row)}
            labelledby={"#{@id}-row-#{id(row, @row_id)}-main"}
          />
        </td>
        <td :if={@row_action != []} class="lui-td lui-td-actions" role="cell">
          {render_slot(@row_action, row)}
        </td>
      </tr>
      <tr
        :if={@row_detail != [] && call(@row_expanded, row)}
        id={"#{@id}-row-#{id(row, @row_id)}-detail"}
        class="lui-tr lui-tr-detail"
        role="row"
      >
        <td
          colspan={width(@col, @row_action, @row_toggle, @checkboxes?)}
          class="lui-td lui-td-detail"
          role="cell"
        >
          {render_slot(@row_detail, row)}
        </td>
      </tr>
    <% end %>
    """
  end

  defp list_rows(assigns) do
    ~H"""
    <div
      :for={{at, row} <- @entries}
      id={is_binary(at) && at}
      class={[
        "lui-dt-list-row",
        mark(at, row, @marks).selected? && "lui-row-selected",
        linked?(row, @row_navigate, @row_patch, @row_click) && "lui-row-linked",
        mark(at, row, @marks).current? && "lui-row-current"
      ]}
      aria-current={mark(at, row, @marks).current? && "true"}
      data-lantern-list-item={linked?(row, @row_navigate, @row_patch, @row_click)}
      data-row-click={command(row, @row_navigate, @row_patch, @row_click)}
      tabindex={tabindex(row, @row_navigate, @row_patch, @row_click)}
    >
      <.row_check
        :if={@checkboxes? && mark(at, row, @marks).selectable?}
        checked={mark(at, row, @marks).selected?}
        row={id(row, @row_id)}
        table={@id}
        target={@target}
      />
      <div id={"#{@id}-row-#{id(row, @row_id)}-main"} class="lui-dt-list-main">
        {render_slot(@list_item, row)}
      </div>
      <div :if={@row_action != []} class="lui-dt-list-actions">
        {render_slot(@row_action, row)}
      </div>
      <.row_link
        :if={link(row, @row_navigate, @row_patch)}
        navigate={call(@row_navigate, row)}
        patch={call(@row_patch, row)}
        labelledby={"#{@id}-row-#{id(row, @row_id)}-main"}
      />
    </div>
    """
  end

  defp cards(assigns) do
    ~H"""
    <div
      :for={{at, row} <- @entries}
      id={is_binary(at) && at}
      class={[
        "lui-dt-card",
        @card_layout == "tile" && "lui-dt-card-tile",
        mark(at, row, @marks).selected? && "lui-row-selected",
        linked?(row, @row_navigate, @row_patch, @row_click) && "lui-row-linked",
        mark(at, row, @marks).current? && "lui-row-current"
      ]}
      role="listitem"
      aria-current={mark(at, row, @marks).current? && "true"}
      data-row-click={command(row, @row_navigate, @row_patch, @row_click)}
      tabindex={command(row, @row_navigate, @row_patch, @row_click) && "0"}
    >
      <.row_check
        :if={@checkboxes? && mark(at, row, @marks).selectable?}
        checked={mark(at, row, @marks).selected?}
        row={id(row, @row_id)}
        table={@id}
        target={@target}
      />
      <div id={"#{@id}-row-#{id(row, @row_id)}-main"} class="lui-dt-card-main">
        {render_slot(@card, row)}
      </div>
      <.row_link
        :if={link(row, @row_navigate, @row_patch)}
        navigate={call(@row_navigate, row)}
        patch={call(@row_patch, row)}
        labelledby={"#{@id}-row-#{id(row, @row_id)}-main"}
      />
      <div :if={@row_action != []} class="lui-dt-card-actions">
        {render_slot(@row_action, row)}
      </div>
    </div>
    """
  end

  defp more_lines(assigns) do
    ~H"""
    <div :if={@second != []} class="lui-dt-second">{render_slot(@second, @row)}</div>
    <div :if={@stacked != []} class="lui-dt-stacked">{render_slot(@stacked, @row)}</div>
    """
  end

  attr(:id, :string, required: true)
  attr(:node, :map, required: true)
  slot(:inner_block, required: true)

  defp tree_cell(assigns) do
    ~H"""
    <div class="lui-tree-cell" style={"--lui-depth: #{@node.depth}"}>
      <button
        :if={@node.parent?}
        type="button"
        class="lui-dt-row-toggle"
        data-part="tree-toggle"
        data-open={@node.open?}
        aria-expanded={to_string(@node.open?)}
        aria-label={Shared.translate("Rows below")}
      >
        <Icon.icon name="chevron-right" />
      </button>
      <div id={@id} class="lui-tree-main">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  # A row that only moves in needs no others, so its rows can be a stream.
  defp node(row, indent, _row_id) when is_function(indent),
    do: %{depth: indent.(row), parent?: false, open?: false, hidden?: false}

  defp node(row, tree, row_id), do: tree[id(row, row_id)]

  # What the browser starts from: the level of each row, and whether a closed row hides it.
  defp tree(%{bands: bands} = assigns) do
    rows = for {_label, rows} <- bands, {_at, row} <- rows, do: {row, assigns.row_depth.(row)}
    below = rows |> Enum.drop(1) |> Enum.map(&elem(&1, 1))

    {nodes, _closed} =
      rows
      |> Enum.zip(below ++ [0])
      |> Enum.map_reduce(nil, fn {{row, depth}, next}, closed ->
        hidden? = closed != nil and depth > closed
        parent? = next > depth
        open? = parent? and !!call(assigns.row_open, row)

        node = %{depth: depth, parent?: parent?, open?: open?, hidden?: hidden?}
        closed = if hidden?, do: closed, else: if(parent? and !open?, do: depth)
        {{id(row, assigns.row_id), node}, closed}
      end)

    Map.new(nodes)
  end

  # Named by the first cell, or by the whole card or line.
  attr(:checked, :boolean, required: true)
  attr(:row, :any, required: true)
  attr(:table, :string, required: true)
  attr(:target, :any, required: true)

  defp row_check(assigns) do
    ~H"""
    <input
      type="checkbox"
      class="lui-checkbox lui-dt-check"
      form=""
      checked={@checked}
      phx-click="toggle_select"
      phx-value-id={@row}
      phx-value-table={@table}
      phx-target={@target}
      aria-label={Shared.translate("Select row")}
      aria-labelledby={"#{@table}-row-#{@row}-main"}
    />
    """
  end

  # A real link stretched over the row, so Enter, a middle click and "open in new tab" work.
  attr(:navigate, :string, required: true)
  attr(:patch, :string, required: true)
  attr(:labelledby, :string, required: true)

  defp row_link(assigns) do
    ~H"""
    <.link navigate={@navigate} patch={@patch} class="lui-row-link" aria-labelledby={@labelledby}></.link>
    """
  end

  @doc """
  A menu with the actions of one row, behind a button at its end.

      <.data_table id="keys" rows={@keys} meta={@meta} path={~p"/keys"}>
        <:col :let={key} label="Name">{key.name}</:col>
        <:row_action :let={key}>
          <.row_menu id={"key-\#{key.id}"} label={"Actions for \#{key.name}"}>
            <.dropdown_button phx-click="rename" phx-value-id={key.id}>Rename</.dropdown_button>
          </.row_menu>
        </:row_action>
      </.data_table>
  """
  attr(:id, :string, required: true, doc: "Id of the menu, different in each row.")

  attr(:label, :string,
    default: nil,
    doc: "Name of the button for screen readers. Say which row it is. Without it: `Row actions`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes for the menu.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the outer element.")
  slot(:inner_block, required: true, doc: "The items: `dropdown_button` and `dropdown_link`.")

  def row_menu(assigns) do
    ~H"""
    <Dropdown.dropdown id={@id} placement="bottom-end" class={@class} {@rest}>
      <:toggle>
        <Button.button
          variant="ghost"
          size="sm"
          label={@label || Shared.translate("Row actions")}
          class="lui-row-menu-trigger"
        >
          <Icon.icon name="ellipsis-vertical" />
        </Button.button>
      </:toggle>
      {render_slot(@inner_block)}
    </Dropdown.dropdown>
    """
  end

  # ── What to show ──────────────────────────────────────────────────────────

  # `assign` marks a value as changed on every render, and LiveView would send the toolbar, the
  # headers and the pages again with every row. This does it only when a source has changed.
  defp derive(assigns, key, sources, fun) do
    if Enum.any?(sources, &changed?(assigns, &1)),
      do: assign(assigns, key, fun.(assigns)),
      else: Map.put(assigns, key, fun.(assigns))
  end

  defp view(%{active_view: view, layouts: layouts}),
    do: if(view in layouts, do: view, else: hd(layouts))

  # At most two, so that one click is enough to switch.
  defp layouts(assigns) do
    slots = slots(assigns)
    slots = if assigns.board == [], do: slots, else: [hd(slots), "board"]

    case assigns.views && Enum.filter(slots, &(&1 in Enum.map(assigns.views, fn v -> "#{v}" end))) do
      [_ | _] = allowed -> allowed
      _ -> slots
    end
  end

  defp slots(assigns) do
    case {assigns.list_item != [], assigns.card != [], assigns.col != []} do
      {true, true, _} -> ["list", "cards"]
      {true, false, true} -> ["list", "table"]
      {false, true, true} -> ["table", "cards"]
      {true, false, false} -> ["list"]
      {false, true, false} -> ["cards"]
      _ -> ["table"]
    end
  end

  # `[{label, [{at, row}]}]`, with a label only when there is more than one band. `at` is the
  # marks of the row. A stream goes through as it is: only `for` in a template can read it, its
  # `at` is the DOM id, and its rows look up their marks in `@marks`.
  defp bands(%{group: nil, rows: %LiveStream{} = rows}), do: [{nil, rows}]
  defp bands(%{group: nil, rows: rows} = assigns), do: [{nil, entries(rows, assigns)}]

  defp bands(%{group: groups} = assigns) do
    case Enum.reject(groups, fn {_label, rows} -> rows == [] end) do
      [] -> [{nil, []}]
      [{_label, rows}] when not assigns.label_lone_group -> [{nil, entries(rows, assigns)}]
      bands -> for {label, rows} <- bands, do: {label, entries(rows, assigns)}
    end
  end

  defp entries(rows, assigns), do: Enum.map(rows, &{marks(&1, assigns), &1})

  defp marks(row, assigns),
    do: %{
      selected?: selected?(row, assigns),
      current?: current?(row, assigns),
      selectable?: selectable?(row, assigns),
      arrived?: !!call(assigns.row_arrived, row)
    }

  defp mark(%{} = marks, _row, _assigns), do: marks
  defp mark(_dom_id, row, assigns), do: marks(row, assigns)

  defp flat([_one] = bands), do: bands
  defp flat(bands), do: [{nil, Enum.flat_map(bands, &elem(&1, 1))}]

  defp stream?(%{group: group, rows: rows}), do: is_nil(group) and is_struct(rows, LiveStream)

  # Rows that are on their way are not none, and a board says itself that it has none.
  defp empty?(%{waiting: waiting}) when waiting > 0, do: false
  defp empty?(%{view: "board"}), do: false
  defp empty?(%{bands: [{nil, %LiveStream{}}], meta: meta}), do: total(meta) == 0
  defp empty?(%{bands: bands}), do: bands == [{nil, []}]

  defp waiting(%{loading: true}), do: 8
  defp waiting(%{loading: count}), do: count || 0

  defp faded?(%{empty?: empty?, empty_rows: rows?, params: params}),
    do: empty? and rows? and filters_in(params) == []

  # The numbers of the rows to hold a place for.
  defp places(%{faded?: true}), do: Enum.to_list(1..5)
  defp places(%{waiting: waiting}), do: Enum.to_list(1..waiting//1)

  defp checkboxes?(%{show_checkboxes: nil, bulk_action: actions}), do: actions != []
  defp checkboxes?(%{show_checkboxes: show?}), do: show?

  defp width(cols, action, toggle, checkboxes?),
    do: max(length(cols) + Enum.count([action != [], toggle, checkboxes?], & &1), 1)

  # Who said what a narrow table shows gets that. Any other one stacks.
  defp narrow(cols, stacked),
    do: if(stacked != [] or Enum.any?(cols, & &1[:hide_below]), do: "scroll", else: "stack")

  # ── One row ───────────────────────────────────────────────────────────────

  defp call(nil, _row), do: nil
  defp call(fun, row), do: fun.(row)

  defp id(row, nil), do: row.id
  defp id(row, fun), do: fun.(row)

  defp link(row, navigate, patch), do: call(navigate, row) || call(patch, row)

  defp command(row, nil, nil, click), do: call(click, row)
  defp command(_row, _navigate, _patch, _click), do: nil

  defp linked?(_row, nil, nil, nil), do: false
  defp linked?(row, nil, nil, click), do: !!call(click, row)
  defp linked?(row, navigate, patch, _click), do: !!link(row, navigate, patch)

  # `data-lantern-list-nav` moves the focus from row to row. A row without a tabindex of its own
  # would lose it when a patch takes away the one from the browser.
  defp tabindex(row, navigate, patch, click) do
    cond do
      command(row, navigate, patch, click) -> "0"
      linked?(row, navigate, patch, click) -> "-1"
      true -> nil
    end
  end

  defp current?(_row, %{current_id: nil}), do: false
  defp current?(row, a), do: to_string(id(row, a.row_id)) == to_string(a.current_id)

  defp selectable?(_row, %{row_selectable: nil}), do: true
  defp selectable?(row, %{row_selectable: fun}), do: !!fun.(row)

  defp selected?(row, %{all_matching?: true} = a),
    do: selectable?(row, a) and id(row, a.row_id) not in a.excluded_ids

  defp selected?(row, a), do: id(row, a.row_id) in a.selected_ids

  # `:all`, `:some` or `:none` of the rows on this page.
  defp page_selected(%{marks: %{}, selected: selected} = assigns) do
    cond do
      selected == 0 -> :none
      selected == assigns.selectable -> :all
      true -> :some
    end
  end

  defp page_selected(%{bands: bands}) do
    marks =
      for {_label, rows} <- bands,
          {%{selectable?: true} = at, _row} <- rows,
          uniq: true,
          do: at.selected?

    case marks do
      [true] -> :all
      [_, _] -> :some
      _ -> :none
    end
  end

  defp selected_count(%{all_matching?: true} = a),
    do: max(a.selectable - Enum.count(a.excluded_ids), 0)

  defp selected_count(%{selected_ids: selected}), do: Enum.count(selected)

  # `Map.get`: a `Flop.Meta` is a struct.
  defp total(meta), do: Map.get(meta, :total_count) || 0

  defp count(nil, text, count), do: Shared.translate(text, count: count)
  defp count(label, _text, count), do: String.replace(label, "%{count}", to_string(count))

  defp name(filter), do: filter[:label] || to_string(filter.field)

  defp sortable?(col), do: !!(col[:sortable] && col[:field])

  # ── The query ─────────────────────────────────────────────────────────────
  # Every link starts from the current query, so sorting keeps the filters and paging the sort.

  defp params(%{meta: meta, layouts: layouts, view: view} = assigns) do
    params = Map.get(meta, :params) || %{}
    # `Plug.Conn.Query` cannot encode a list of maps.
    params =
      if is_list(params["filters"]), do: put_filters(params, params["filters"]), else: params

    # Flop does not know these two, so they are not in its params.
    params = if match?([_, _], layouts), do: Map.put(params, "view", view), else: params
    if assigns.expandable && assigns.expanded, do: Map.put(params, "expand", "1"), else: params
  end

  defp url(path, params) when params == %{}, do: path
  defp url(path, params), do: path <> "?" <> Plug.Conn.Query.encode(params)

  defp page_url(path, params, meta, change) do
    size = change[:page_size] || flop(meta, :page_size)
    params = Map.put(params, "page", change.page)
    url(path, if(size, do: Map.put(params, "page_size", size), else: params))
  end

  defp expand_url(path, params, true), do: url(path, Map.delete(params, "expand"))
  defp expand_url(path, params, _expanded), do: url(path, Map.put(params, "expand", "1"))

  defp sort_url(path, params, meta, field) do
    direction = if sort(params, meta, field) == "ascending", do: "desc", else: "asc"

    url(
      path,
      params
      |> Map.merge(%{"order_by" => [to_string(field)], "order_directions" => [direction]})
      |> Map.delete("page")
    )
  end

  defp headers(cols, path, params, meta) do
    for col <- cols do
      if sortable?(col),
        do: {col, sort(params, meta, col.field), sort_url(path, params, meta, col.field)},
        else: {col, nil, nil}
    end
  end

  # The value of `aria-sort`.
  defp sort(params, meta, field) do
    {by, directions} = order(params, meta)

    cond do
      by != [to_string(field)] -> "none"
      match?(["desc" <> _ | _], directions) -> "descending"
      true -> "ascending"
    end
  end

  defp order(params, meta) do
    [by, directions] =
      for key <- [:order_by, :order_directions] do
        (params[to_string(key)] || flop(meta, key)) |> List.wrap() |> Enum.map(&to_string/1)
      end

    {by, directions}
  end

  defp flop(meta, key), do: Map.get(Map.get(meta, :flop) || %{}, key)

  # `params["filters"]` is a list, or a map like `%{"0" => filter}`.
  defp filters_in(%{"filters" => %{} = filters}) do
    filters
    |> Enum.sort_by(fn {key, _filter} ->
      case Integer.parse(to_string(key)) do
        {index, ""} -> {0, index}
        _ -> {1, to_string(key)}
      end
    end)
    |> Enum.map(&elem(&1, 1))
    |> Enum.filter(&filter?/1)
  end

  defp filters_in(%{"filters" => filters}) when is_list(filters),
    do: Enum.filter(filters, &filter?/1)

  defp filters_in(_params), do: []

  # The address can hold anything, such as `filters[0]=x` or a map as the value.
  defp filter?(%{} = filter) do
    for(key <- ["field", "op", "value"], part <- List.wrap(filter[key]), do: part)
    |> Enum.all?(&(!is_list(&1) and String.Chars.impl_for(&1)))
  end

  defp filter?(_), do: false

  defp put_filters(params, filters) do
    params = Map.drop(params, ["page", "filters"])
    indexed = for {filter, i} <- Enum.with_index(filters), into: %{}, do: {to_string(i), filter}
    if filters == [], do: params, else: Map.put(params, "filters", indexed)
  end

  defp find_filter(params, field, op \\ nil) do
    field = to_string(field)
    Enum.find(filters_in(params), &(&1["field"] == field and (is_nil(op) or &1["op"] == op)))
  end

  # The search box has the filters of its field and operator. A `:filter` on the same field with
  # another operator is a filter of its own.
  defp search?(filter, field, op),
    do: filter["field"] == to_string(field) and op(filter) == op

  defp search_value(params, field, op),
    do: to_string((Enum.find(filters_in(params), &search?(&1, field, op)) || %{})["value"])

  defp op(filter), do: to_string(filter["op"] || "==")

  defp filter_value(params, field, op \\ nil),
    do: to_string((find_filter(params, field, op) || %{})["value"])

  defp filter_values(params, field),
    do: List.wrap((find_filter(params, field) || %{})["value"])

  defp current_op(params, filter, default),
    do: (find_filter(params, filter.field) || %{})["op"] || filter[:op] || default

  # The filters without the search. The hook keeps them when the reader searches. When they apply
  # the panel, it keeps those that are not `owned` by a control in it.
  defp kept_filters(params, search_field, search_op, slots) do
    fields = Enum.map(slots, &to_string(&1.field))

    for filter <- filters_in(params), !search?(filter, search_field, search_op) do
      filter
      |> Map.take(["field", "op", "value"])
      |> Map.put("owned", filter["field"] in fields)
    end
  end

  # The search has its own box, which shows it.
  defp chips(assigns) do
    params = Map.get(assigns.meta, :params) || %{}

    for {filter, index} <- Enum.with_index(filters_in(params)),
        filter["value"] not in [nil, "", []],
        !search?(filter, assigns.search_field, assigns.search_op),
        !(assigns.active_tab && filter["field"] in tab_fields(assigns.tab)) do
      slot = Enum.find(assigns.filter, %{}, &(to_string(&1.field) == filter["field"]))
      values = filter["value"] |> List.wrap() |> Enum.map_join(", ", &option_label(slot, &1))

      %{
        index: index,
        text: "#{slot[:label] || filter["field"]}#{op_text(filter["op"])} #{values}"
      }
    end
  end

  defp op_text("!="), do: " is not"
  defp op_text("not_ilike"), do: " does not contain"
  defp op_text(op) when op in [">=", "<=", ">", "<"], do: " #{op}"
  defp op_text(_op), do: ":"

  defp option_label(slot, value) do
    Enum.find_value(slot[:options] || [], to_string(value), fn option ->
      {label, option} =
        case option do
          %{label: label, value: value} -> {label, value}
          {label, value} -> {label, value}
          value -> {value, value}
        end

      if to_string(option) == to_string(value), do: to_string(label)
    end)
  end

  defp chip_url(path, params, indexes) do
    left = for {filter, i} <- Enum.with_index(filters_in(params)), i not in indexes, do: filter
    url(path, put_filters(params, left))
  end

  # The tabs own the fields that any of them filters on. The search and the other filters stay:
  # it is the same question, one tab over.
  defp tab_url(path, params, tabs, tab, field, op) do
    {_owned, others} = split_filters(params, tabs, field, op)
    url(path, put_filters(params, tab_filters(tab) ++ others))
  end

  defp active_tab(%{tab: tabs} = assigns) do
    params = Map.get(assigns.meta, :params) || %{}
    {owned, _others} = split_filters(params, tabs, assigns.search_field, assigns.search_op)

    index =
      Enum.find_index(tabs, &(comparable(tab_filters(&1)) == comparable(owned)))

    index && "tab-#{index}"
  end

  defp split_filters(params, tabs, field, op) do
    fields = tab_fields(tabs)

    params
    |> filters_in()
    |> Enum.split_with(&(&1["field"] in fields and !search?(&1, field, op)))
  end

  defp tab_filters(tab), do: Enum.map(tab[:filters] || [], &string_keys/1)

  defp tab_fields(tabs),
    do: for(tab <- tabs, filter <- tab_filters(tab), do: to_string(filter["field"]))

  defp comparable(filters) do
    filters
    |> Enum.map(
      &{to_string(&1["field"]), op(&1),
       Enum.map(List.wrap(&1["value"]), fn v -> to_string(v) end)}
    )
    |> Enum.sort()
  end

  defp string_keys(filter), do: Map.new(filter, fn {key, value} -> {to_string(key), value} end)
end
