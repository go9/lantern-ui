defmodule LanternUI.Components.Board do
  @moduledoc """
  Columns of cards that people move from one to the next. `board/1` holds a `board_column/1` for
  each state, and those hold a `board_card/1` for each thing.

  Moves are those of `sortable/1`: drag with the mouse, hold and drag on a touch screen, or press
  Alt with an arrow key. The arrow keys alone go from card to card. On a phone one column fills the
  screen, with the names of all of them above.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Skeleton
  alias LanternUI.Components.Sortable
  alias LanternUI.Shared

  @doc """
      <.board :let={b} id="orders" label="Orders" on_drop="move">
        <.board_column board={b} key="new" title="New" count={2}>
          <.board_card :for={n <- 1..2} id={"order-\#{n}"} value={n} patch={"/orders/\#{n}"}>
            Order {n}
          </.board_card>
        </.board_column>
        <.board_column board={b} key="sent" title="Sent" accepts={["new"]} empty="Nothing sent yet" />
      </.board>

  A move pushes `on_drop` with the `ids`, the keys `from` and `to`, and `before_id`. The card is in
  its new place at once, and after your answer where you rendered it: to refuse a move, change
  nothing. Check every move, because it comes from the browser.

  The board is as high as its place. In a place with a height of its own each column scrolls.

  `flush` takes the frames of the columns away, for a board that is the page. As the `:board` of a
  `data_table/1` it is another view of its rows.
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:label, :string, required: true, doc: "Name for screen readers.")
  attr(:on_drop, :string, required: true, doc: "Event pushed on a move.")

  attr(:reorder, :boolean,
    default: false,
    doc: "Cards have a place in their column, so people drop between them."
  )

  attr(:start, :string, default: nil, doc: "Key of the column that a phone shows first.")
  attr(:flush, :boolean, default: false, doc: "No border and no fill around the columns.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(phx-target),
    doc: "HTML attributes. `phx-target` sends moves and `on_collapse` to a LiveComponent."
  )

  slot(:inner_block,
    required: true,
    doc: "`board_column/1` elements. Receives the board: `<.board :let={b}>`."
  )

  def board(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-board", @class])}
      role="region"
      aria-label={@label}
      phx-hook="LanternBoard"
      data-flush={@flush}
      data-start={@start}
      {@rest}
    >
      <nav id={"#{@id}-nav"} aria-label={Shared.translate("Columns")} phx-update="ignore"></nav>
      <div data-part="columns">
        {render_slot(@inner_block, %{
          id: @id,
          on_drop: @on_drop,
          reorder: @reorder,
          target: @rest[:"phx-target"]
        })}
      </div>
    </div>
    """
  end

  @doc """
  One column of a `board/1`, with `board_card/1` elements in it.

      <.board :let={b} id="reports" label="Reports" on_drop="move">
        <.board_column board={b} key="done" title="Done" count="90+" accepts={["review"]}
          shortcut="d" open={false} on_collapse="toggle" />
      </.board>

  `open={false}` makes it a strip that still takes cards; leave its cards out then. The button sends
  `on_collapse` with the key in `"column"`.
  """
  attr(:board, :map, required: true, doc: "The board from `<.board :let={b}>`: `board={b}`.")
  attr(:key, :string, required: true, doc: "Names the column in `from` and `to`.")
  attr(:title, :string, required: true, doc: "Its heading.")
  attr(:count, :any, default: nil, doc: "How many there are, after the title.")

  attr(:accepts, :list,
    default: nil,
    doc: "Keys of the columns it takes cards from. `nil` takes from all, `[]` from none."
  )

  attr(:shortcut, :string,
    default: nil,
    doc: "Letter that sends the focused card here, such as `d`."
  )

  attr(:empty, :string, default: nil, doc: "A quiet line when it has no cards.")
  attr(:open, :boolean, default: true, doc: "`false` leaves only a strip with its name.")

  attr(:loading, :any,
    default: nil,
    doc: "How many cards to hold a place for while they are read. Nothing says a count then."
  )

  attr(:on_collapse, :any, default: nil, doc: "Event of the button that folds the column.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:leading, doc: "An icon or glyph in front of the title.")
  slot(:actions, doc: "A control at the end of the heading.")
  slot(:inner_block, doc: "`board_card/1` elements.")
  slot(:footer, doc: "A line below the cards, such as \"Newest 50 of 90\".")

  def board_column(assigns) do
    assigns =
      assign(assigns, id: "#{assigns.board.id}-#{assigns.key}", open: assigns.open != false)

    ~H"""
    <section
      class={Class.merge(["lui-board-column", @class])}
      aria-labelledby={"#{@id}-title"}
      data-collapsed={!@open}
      aria-busy={@loading && "true"}
      {@rest}
    >
      <header>
        {render_slot(@leading)}
        <h3 id={"#{@id}-title"}>{@title}</h3>
        <span :if={@count || @loading} data-part="count">{if !@loading, do: @count}</span>
        <span :if={@open && @actions != []}>{render_slot(@actions)}</span>
        <Button.button
          :if={@on_collapse}
          type="button"
          size="icon-xs"
          variant="ghost"
          aria-expanded={to_string(@open)}
          label={
            if @open,
              do: Shared.translate("Hide %{name}", name: @title),
              else: Shared.translate("Show %{name}", name: @title)
          }
          phx-click={@on_collapse}
          phx-value-column={@key}
          phx-target={@board.target}
        >
          <Icon.icon name={if @open, do: "chevron-left", else: "chevron-right"} />
        </Button.button>
      </header>
      <Sortable.sortable
        id={@id}
        key={@key}
        group={@board.id}
        on_drop={@board.on_drop}
        reorder={@board.reorder}
        accepts={@accepts}
        aria-label={@title}
        phx-target={@board.target}
        data-shortcut={@shortcut}
      >
        <ol :if={@open}>
          <li :for={_ <- 1..(@loading || 0)//1} class="lui-board-card" aria-hidden="true">
            <div><Skeleton.skeleton variant="text" style="width:4rem" /></div>
            <span data-part="main"><Skeleton.skeleton variant="text" style="width:80%" /></span>
            <div><Skeleton.skeleton variant="text" style="width:5rem" /></div>
          </li>
          {if !@loading, do: render_slot(@inner_block)}
        </ol>
        <p :if={@empty && @open}>{@empty}</p>
      </Sortable.sortable>
      <footer :if={@footer != [] && @open}>{render_slot(@footer)}</footer>
    </section>
    """
  end

  @doc """
  A card of a `board_column/1`. With a link or `on_click` all of it opens the thing, and controls in
  the `:header` and `:footer` still work.

      <.board_card id="bug-7" value={7} on_click="open" color="danger">
        <:header><.badge size="sm">Bug</.badge> <span>2h</span></:header>
        Nothing happens on Save
        <:footer>Ada <.button size="xs">Take it</.button></:footer>
      </.board_card>
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:value, :any, required: true, doc: "What `ids` and `before_id` say for this card.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")

  attr(:on_click, :any,
    default: nil,
    doc: "Instead of a link: event, sent with the `value` as `id`, or a `JS` command."
  )

  attr(:locked, :boolean, default: false, doc: "It stays in its column.")

  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral primary accent info success warning danger promo),
    doc: "An edge in this color. Say in words what it means too."
  )

  attr(:fresh, :boolean, default: false, doc: "It just came: a ring that fades.")
  attr(:busy, :boolean, default: false, doc: "It waits for something: grey, and it stays.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, and `phx-target` for `on_click`.")
  slot(:header, doc: "A small line above. The last thing goes to its end.")
  slot(:inner_block, required: true, doc: "What it is, in two lines at most.")
  slot(:footer, doc: "A small line below. A control in it stays above the link.")

  def board_card(assigns) do
    assigns = assign(assigns, :link?, !!(assigns.navigate || assigns.patch || assigns.href))

    if assigns.link? && assigns.on_click,
      do: raise(ArgumentError, "board_card: `on_click` or a link, not both")

    ~H"""
    <li
      id={@id}
      class={Class.merge(["lui-board-card", @class])}
      data-part="item"
      data-id={@value}
      data-locked={@locked || @busy}
      draggable={!@locked && !@busy && "true"}
      tabindex={!@link? && !@on_click && "0"}
      data-color={@color != "neutral" && @color}
      data-fresh={@fresh}
      aria-busy={@busy && "true"}
      {@rest}
    >
      <div :if={@header != []}>{render_slot(@header)}</div>
      <.link
        :if={@link?}
        navigate={@navigate}
        patch={@patch}
        href={@href}
        data-part="main"
        draggable="false"
      >{render_slot(@inner_block)}</.link>
      <button
        :if={@on_click}
        type="button"
        data-part="main"
        phx-click={@on_click}
        phx-value-id={@value}
        phx-target={@rest[:"phx-target"]}
      >
        {render_slot(@inner_block)}
      </button>
      <span :if={!@link? && !@on_click} data-part="main">{render_slot(@inner_block)}</span>
      <div :if={@footer != []}>{render_slot(@footer)}</div>
    </li>
    """
  end
end
