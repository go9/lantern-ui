defmodule LanternUI.Components.Table do
  @moduledoc """
  A table that you write row by row: `table/1` around `table_head/1` and `table_body/1`, with
  a `table_row/1` for each row. `table_placeholder_row/1` is a last row that adds one.

  For rows that people sort, filter, select or page through, use `data_table`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @doc """
  The frame. In a narrow one, such as on a phone, a row is a block instead of a line of columns:
  its first cell on top, then the others, one after another. See `label` and `hide_below` of
  `table_row/1`.

      <.table>
        <.table_head>
          <:col>Order</:col>
          <:col numeric>Total</:col>
        </.table_head>
        <.table_body>
          <.table_row :for={order <- @orders}>
            <:cell>{order.name}</:cell>
            <:cell numeric>{order.total}</:cell>
          </.table_row>
        </.table_body>
      </.table>

  The keyboard can scroll a wide table without links or buttons when you make the frame a
  region:

      <.table tabindex="0" role="region" aria-label="Orders">
        <.table_body><.table_row><:cell>Desk lamp</:cell></.table_row></.table_body>
      </.table>

  With `flush` it stands on the page itself, without a border or a fill. The lines between the
  rows stay:

      <.table flush>
        <.table_head><:col>Order</:col></.table_head>
        <.table_body><.table_row><:cell>Desk lamp</:cell></.table_row></.table_body>
      </.table>

  Numbers and switches that only make sense below their title stay in columns with
  `narrow="scroll"`:

      <.table narrow="scroll">
        <.table_head><:col>Event</:col><:col>In the app</:col><:col>Email</:col></.table_head>
        <.table_body><.table_row><:cell>Deploy failed</:cell><:cell>On</:cell><:cell>Off</:cell></.table_row></.table_body>
      </.table>

  For more rows and columns than fit, such as the result of a query, `sticky` keeps the first
  column in place, and the header too once the frame has a height. `aria-busy="true"` dims the
  rows while the next ones load:

      <.table sticky aria-busy={to_string(@loading)} style="max-height: 24rem" tabindex="0" role="region" aria-label="Result">
        <.table_head><:col :for={name <- @columns}>{name}</:col></.table_head>
        <.table_body>
          <.table_row :for={row <- @rows}><:cell :for={value <- row} truncate>{value}</:cell></.table_row>
        </.table_body>
      </.table>
  """
  attr(:sticky, :boolean,
    default: false,
    doc: "The first column and the header stay in place while the rest scrolls."
  )

  attr(:narrow, :string,
    default: nil,
    values: [nil, "stack", "scroll"],
    doc:
      "In a frame below 32rem: `stack` puts the cells of a row below each other, `scroll` keeps the " <>
        "columns and scrolls sideways. Default: `stack`, and `scroll` with `sticky`."
  )

  attr(:align, :string,
    default: "center",
    values: ~w(center top),
    doc:
      "`top` puts every cell at the top of its row, so that words, badges and small controls are on its first line."
  )

  attr(:flush, :boolean, default: false, doc: "No border and no fill.")
  attr(:class, :any, default: nil, doc: "Extra classes for the frame.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the frame.")
  slot(:inner_block, required: true, doc: "A `table_head` and a `table_body`.")

  def table(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-table-wrap", @sticky && "lui-table-sticky", @class])}
      data-narrow={@narrow || if(@sticky, do: "scroll", else: "stack")}
      data-align={@align}
      data-flush={@flush}
      {@rest}
    >
      <%!-- The roles say again what the elements are: a browser forgets it when CSS stacks them. --%>
      <table class="lui-table" role="table">
        {render_slot(@inner_block)}
      </table>
    </div>
    """
  end

  @doc """
  The header row. A column without a visible name still needs one for screen readers:

      <.table_head>
        <:col>Region</:col>
        <:col><span class="lui-sr-only">Actions</span></:col>
      </.table_head>

  A column with a `sort` is a link that sorts. The page keeps the order as one string, `"name"`
  up and `"-name"` down, and makes the URL:

      <.table_head sort={@sort} patch_fn={&~p"/projects?sort=\#{&1}"}>
        <:col sort="name">Project</:col>
        <:col sort="cost" sort_first="desc" numeric>Cost</:col>
      </.table_head>

  A title with `patch` or `on_click` chooses its column. See `table_row/1` for the cells.
  """
  attr(:sort, :string, default: nil, doc: "The order now: a column's `sort`, with `-` when down.")

  attr(:patch_fn, :any,
    default: nil,
    doc: "Function from the new order to the URL to patch. Columns with a `sort` need it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `thead`.")

  slot :col, doc: "The header of one column." do
    attr(:sort, :string, doc: "Name of this column in the order. Makes the title a link.")
    attr(:sort_first, :string, values: ~w(asc desc), doc: "Direction of the first press. `asc`.")
    attr(:selected, :boolean, doc: "Tints the title: this column is the chosen one.")
    attr(:patch, :string, doc: "The whole title is a link that changes the URL.")
    attr(:on_click, :any, doc: "The whole title is a button. Event name or `JS` command.")
    attr(:numeric, :boolean, doc: "Lines up with cells that are `numeric`.")

    attr(:hide_below, :string,
      values: ~w(sm md lg),
      doc: "Not in a table narrower than 40, 48 or 64rem. Give its cells the same."
    )

    attr(:class, :any, doc: "Extra classes.")
  end

  slot(:inner_block, doc: "`th` elements of your own, after the columns.")

  def table_head(assigns) do
    ~H"""
    <thead class={Class.merge(["lui-thead", @class])} role="rowgroup" {@rest}>
      <tr role="row">
        <th
          :for={col <- @col}
          class={
            Class.merge([
              "lui-th",
              col[:numeric] && "lui-th-num",
              col[:selected] && "lui-td-selected",
              col[:class]
            ])
          }
          data-hide-below={col[:hide_below]}
          scope="col"
          role="columnheader"
          aria-sort={col[:sort] && direction(@sort, col.sort)}
        >
          <%= if col[:sort] do %>
            <.link patch={@patch_fn.(next(@sort, col))} class="lui-th-sort">
              {render_slot(col)}
              <span class="lui-th-sort-icon" aria-hidden="true">
                {Shared.sort_arrow(direction(@sort, col.sort))}
              </span>
            </.link>
          <% else %>
            <.press slot={col}>{render_slot(col)}</.press>
          <% end %>
        </th>
        {render_slot(@inner_block)}
      </tr>
    </thead>
    """
  end

  # The value of `aria-sort`.
  defp direction(name, name), do: "ascending"
  defp direction("-" <> name, name), do: "descending"
  defp direction(_sort, _name), do: "none"

  defp next(sort, %{sort: name} = col) do
    case direction(sort, name) do
      "ascending" -> "-" <> name
      "descending" -> name
      "none" -> if col[:sort_first] == "desc", do: "-" <> name, else: name
    end
  end

  @doc """
  The rows. For a stream, give it an `id` and `phx-update`, and give each row its id:

      <.table_body id="orders" phx-update="stream">
        <.table_row :for={{id, order} <- @streams.orders} id={id}>
          <:cell>{order.name}</:cell>
        </.table_row>
        <:empty>No orders yet.</:empty>
      </.table_body>

  `:empty` shows while there are no rows, also in a stream.

  Rows of different kinds with the same columns are one table. Give each kind a body with a
  `title`:

      <.table_body title="Delete these first">
        <.table_row><:cell>Apps</:cell><:cell numeric>6</:cell></.table_row>
      </.table_body>
      <.table_body title="Goes with it">
        <.table_row><:cell>Members</:cell><:cell numeric>5</:cell></.table_row>
      </.table_body>
  """
  attr(:title, :string, default: nil, doc: "A line above these rows that names them.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `tbody`.")
  slot(:inner_block, required: true, doc: "The rows.")
  slot(:empty, doc: "One line for when there are no rows. It can hold a link.")

  def table_body(assigns) do
    ~H"""
    <tbody class={Class.merge(["lui-tbody", @class])} role="rowgroup" aria-label={@title} {@rest}>
      <tr :if={@title} id={@rest[:id] && "#{@rest.id}-title"} class="lui-tr-title" role="row">
        <th scope="rowgroup" role="rowheader" colspan="100">{@title}</th>
      </tr>
      <%!-- CSS hides it next to a row. A stream needs the id. --%>
      <tr
        :if={@empty != []}
        id={@rest[:id] && "#{@rest.id}-empty"}
        class="lui-tr lui-tr-empty"
        role="row"
      >
        <td class="lui-td" role="cell" colspan="100">{render_slot(@empty)}</td>
      </tr>
      {render_slot(@inner_block)}
    </tbody>
    """
  end

  @doc """
  One row, with its cells in the order of the columns. `selected` tints it:

      <.table_row selected>
        <:cell>Frankfurt</:cell>
        <:cell numeric>18 ms</:cell>
      </.table_row>

  With `navigate`, `patch` or `href` the whole row is a link, named by its first cell. Links and
  buttons in the other cells still work:

      <.table_row navigate={~p"/orders/1"}>
        <:cell truncate>Desk lamp with a very long name</:cell>
        <:cell><.button size="sm">Ship</.button></:cell>
      </.table_row>

  Color alone does not tell a screen reader which row it is. Say it in a cell, or with
  `aria-current="true"`.

  In a table that people choose from, each cell can be the thing to press. `selected` tints it and
  tells a screen reader, and `depth` puts a row below another one:

      <.table_row depth={1}>
        <:cell>Friday</:cell>
        <:cell selected={@slot == "fri-9"} on_click={JS.push("pick", value: %{slot: "fri-9"})}>Free</:cell>
        <:cell colspan={2}>Closed in the afternoon</:cell>
      </.table_row>

  A narrow table has no titles above its cells. `label` says it there, for a value that does not
  explain itself, and `hide_below` leaves out what nobody needs to choose a row:

      <.table_row navigate={~p"/hosts/1"}>
        <:cell>Frankfurt</:cell>
        <:cell>Running</:cell>
        <:cell numeric label="Load">18%</:cell>
        <:cell hide_below="sm">10.0.0.4</:cell>
      </.table_row>

  `arrived` marks a row that was just added, with a short tint and a check, so that people find
  it. It runs once; take it away when you like:

      <.table_row arrived={@file.id == @added}>
        <:cell>size-guide.pdf</:cell>
      </.table_row>

  `:detail` is the whole width under the row, for a small form or a question about it. Not in a
  stream:

      <.table_row>
        <:cell>build-box</:cell>
        <:cell><.button size="sm" phx-click="ask">Revoke</.button></:cell>
        <:detail :if={@asking}>
          <.inline_form
            id="revoke"
            title="Revoke build-box?"
            submit_label="Revoke"
            color="danger"
            on_submit="revoke"
            on_cancel="cancel"
          />
        </:detail>
      </.table_row>
  """
  attr(:selected, :boolean, default: false, doc: "Tints the row.")
  attr(:arrived, :boolean, default: false, doc: "A short tint and a check: it was just added.")
  attr(:depth, :integer, default: 0, doc: "Moves the first cell in, below the row it belongs to.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `tr`.")

  slot :cell, doc: "One cell." do
    attr(:selected, :boolean, doc: "Tints the cell: it is the chosen one.")
    attr(:patch, :string, doc: "The whole cell is a link that changes the URL.")
    attr(:on_click, :any, doc: "The whole cell is a button. Event name or `JS` command.")
    attr(:colspan, :integer, doc: "Number of columns it takes.")
    attr(:numeric, :boolean, doc: "Lines up numbers on the right.")
    attr(:label, :string, doc: "Shows before the value where the row is stacked.")

    attr(:main, :boolean,
      doc: "The cell on top where the row is stacked. Default: the first one."
    )

    attr(:actions, :boolean,
      doc:
        "Buttons and links that do something. Where the row is stacked they are at the end of its " <>
          "first line. A button or menu in the last cell is there by itself."
    )

    attr(:hide_below, :string,
      values: ~w(sm md lg),
      doc: "Not in a table narrower than 40, 48 or 64rem. Give its title the same."
    )

    attr(:truncate, :boolean,
      doc: "One line, cut off at the end. The column takes the width left."
    )

    attr(:class, :any, doc: "Extra classes.")
  end

  slot(:inner_block, doc: "`td` elements of your own, after the cells.")
  slot(:detail, doc: "What stands under the row, as wide as the table.")

  def table_row(assigns) do
    assigns =
      assign(assigns,
        linked?: !!(assigns.navigate || assigns.patch || assigns.href),
        main: Enum.find_index(assigns.cell, & &1[:main]) || 0
      )

    ~H"""
    <tr
      class={
        Class.merge([
          "lui-tr",
          @selected && "lui-tr-selected",
          @arrived && "lui-tr-arrived",
          @linked? && "lui-row-linked",
          @class
        ])
      }
      role="row"
      {@rest}
    >
      <td
        :for={{cell, index} <- Enum.with_index(@cell)}
        class={
          Class.merge([
            "lui-td",
            cell[:numeric] && "lui-td-num",
            cell[:truncate] && "lui-td-truncate",
            cell[:selected] && "lui-td-selected",
            cell[:class]
          ])
        }
        role="cell"
        data-main={index == @main}
        data-actions={cell[:actions]}
        data-label={cell[:label]}
        data-hide-below={cell[:hide_below]}
        colspan={cell[:colspan]}
      >
        <.cell truncate={cell[:truncate]} depth={index == 0 && @depth}>
          <.link
            :if={@linked? && index == 0}
            navigate={@navigate}
            patch={@patch}
            href={@href}
            class="lui-row-main"
          >
            {render_slot(cell)}
          </.link>
          <.press :if={!@linked? || index > 0} slot={cell}>{render_slot(cell)}</.press>
        </.cell>
      </td>
      {render_slot(@inner_block)}
    </tr>
    <tr :if={@detail != []} class="lui-tr lui-tr-detail" role="row">
      <td class="lui-td lui-td-detail" role="cell" colspan="100">{render_slot(@detail)}</td>
    </tr>
    """
  end

  defp cell(%{depth: depth} = assigns) when is_integer(depth) and depth > 0 do
    ~H"""
    <div class="lui-tree-cell lui-tree-branch" style={"--lui-depth: #{@depth}"}>
      <div class="lui-tree-main">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  defp cell(%{truncate: true} = assigns), do: ~H"<div>{render_slot(@inner_block)}</div>"
  defp cell(assigns), do: ~H"{render_slot(@inner_block)}"

  # What fills a cell or a column title that people press.
  defp press(%{slot: %{patch: to}} = assigns) when is_binary(to) do
    ~H"""
    <.link patch={@slot.patch} class="lui-td-press" aria-current={@slot[:selected] && "true"}>
      {render_slot(@inner_block)}
    </.link>
    """
  end

  defp press(%{slot: %{on_click: click}} = assigns) when click not in [nil, false] do
    ~H"""
    <button
      type="button"
      class="lui-td-press"
      phx-click={@slot.on_click}
      aria-pressed={to_string(@slot[:selected] == true)}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  defp press(assigns), do: ~H"{render_slot(@inner_block)}"

  @doc """
  A last row that is one button, to add a row or to show more of them.

      <.table_body>
        <.table_row><:cell>Desk lamp</:cell><:cell numeric>2</:cell></.table_row>
        <.table_placeholder_row colspan={2} label="Add item" phx-click="add" />
      </.table_body>
  """
  attr(:colspan, :integer, default: 1, doc: "The number of columns in the table.")
  attr(:label, :string, required: true, doc: "Text.")

  attr(:kbd, :string,
    default: nil,
    doc: "Shortcut shown after the text. It does not bind the key."
  )

  attr(:icon, :string, default: "plus", doc: "Icon before the text.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")
  attr(:class, :any, default: nil, doc: "Extra classes for the `tr`.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the button.")

  def table_placeholder_row(assigns) do
    assigns = Shared.put_defaults(assigns, __MODULE__, :table_placeholder_row)

    ~H"""
    <tr class={Class.merge(["lui-tr", "lui-tr-placeholder", @class])} role="row">
      <td class="lui-td lui-td-placeholder" role="cell" colspan={@colspan}>
        <Button.button
          type={!(@navigate || @patch || @href) && "button"}
          variant="ghost"
          size="sm"
          class="lui-placeholder-action"
          kbd={@kbd}
          navigate={@navigate}
          patch={@patch}
          href={@href}
          {@rest}
        >
          <Icon.icon name={@icon} /> {@label}
        </Button.button>
      </td>
    </tr>
    """
  end
end
