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
  The frame. It scrolls sideways when the table is wider than the page.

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
  """
  attr(:class, :any, default: nil, doc: "Extra classes for the frame.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the frame.")
  slot(:inner_block, required: true, doc: "A `table_head` and a `table_body`.")

  def table(assigns) do
    ~H"""
    <div class={Class.merge(["lui-table-wrap", @class])} {@rest}>
      <table class="lui-table">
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
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `thead`.")

  slot :col, doc: "The header of one column." do
    attr(:numeric, :boolean, doc: "Lines up with cells that are `numeric`.")
    attr(:class, :any, doc: "Extra classes.")
  end

  slot(:inner_block, doc: "`th` elements of your own, after the columns.")

  def table_head(assigns) do
    ~H"""
    <thead class={Class.merge(["lui-thead", @class])} {@rest}>
      <tr>
        <th
          :for={col <- @col}
          class={Class.merge(["lui-th", col[:numeric] && "lui-th-num", col[:class]])}
          scope="col"
        >
          {render_slot(col)}
        </th>
        {render_slot(@inner_block)}
      </tr>
    </thead>
    """
  end

  @doc """
  The rows. For a stream, give it an `id` and `phx-update`, and give each row its id:

      <.table_body id="orders" phx-update="stream">
        <.table_row :for={{id, order} <- @streams.orders} id={id}>
          <:cell>{order.name}</:cell>
        </.table_row>
      </.table_body>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `tbody`.")
  slot(:inner_block, required: true, doc: "The rows.")

  def table_body(assigns) do
    ~H"""
    <tbody class={Class.merge(["lui-tbody", @class])} {@rest}>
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

  Color alone does not tell a screen reader which row it is. Say it in a cell, or with
  `aria-current="true"`.
  """
  attr(:selected, :boolean, default: false, doc: "Tints the row.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the `tr`.")

  slot :cell, doc: "One cell." do
    attr(:numeric, :boolean, doc: "Lines up numbers on the right.")
    attr(:class, :any, doc: "Extra classes.")
  end

  slot(:inner_block, doc: "`td` elements of your own, after the cells.")

  def table_row(assigns) do
    ~H"""
    <tr class={Class.merge(["lui-tr", @selected && "lui-tr-selected", @class])} {@rest}>
      <td
        :for={cell <- @cell}
        class={Class.merge(["lui-td", cell[:numeric] && "lui-td-num", cell[:class]])}
      >
        {render_slot(cell)}
      </td>
      {render_slot(@inner_block)}
    </tr>
    """
  end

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
    <tr class={Class.merge(["lui-tr", "lui-tr-placeholder", @class])}>
      <td class="lui-td lui-td-placeholder" colspan={@colspan}>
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
