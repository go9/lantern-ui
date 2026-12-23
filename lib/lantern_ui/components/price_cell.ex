defmodule LanternUI.Components.PriceCell do
  @moduledoc """
  A button with a name over its price, for picking one of several priced options: the condition
  of a card, the size of a shirt. `price_cell_group/1` puts them in a row with a caption.

  The app formats the prices and owns which cell is `selected`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}

  @doc """
  One option with its price.

      <.price_cell label="NM" price="$42" selected phx-click="pick" phx-value-id="1" />
      <.price_cell label="LP" price="$35" count={2} phx-click="pick" phx-value-id="2" />
      <.price_cell label="HP" disabled />

  It is a toggle button: Tab reaches it, Enter or Space picks it, and a screen reader hears if it
  is pressed.
  """

  attr(:label, :string, required: true, doc: "Name of the option.")

  attr(:price, :string,
    default: nil,
    doc: "The price as text. Without one the cell shows a dash."
  )

  attr(:show_price, :boolean,
    default: true,
    doc: "Set to `false` for an option that has no price at all."
  )

  attr(:selected, :boolean, default: false, doc: "Marks the picked option.")
  attr(:disabled, :boolean, default: false, doc: "The option cannot be picked.")

  attr(:count, :integer,
    default: nil,
    doc: "How many you already have, as `×2` in the corner. `nil` and 0 show nothing."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the button.")

  attr(:rest, :global,
    include: ~w(name value form),
    doc: "`phx-click`, `phx-value-*` and any other attribute of the button."
  )

  def price_cell(assigns) do
    ~H"""
    <button
      type="button"
      class={Class.merge(["lui-price-cell", @class])}
      aria-pressed={to_string(@selected)}
      data-selected={@selected && "true"}
      data-counted={counted?(@count) && "true"}
      disabled={@disabled}
      {@rest}
    >
      <span class="lui-price-cell-label">{@label}</span>
      <span :if={@show_price} class="lui-price-cell-price">{@price || "—"}</span>
      <span :if={counted?(@count)} class="lui-price-cell-count">
        <span aria-hidden="true">×{@count}</span><span class="lui-sr-only">, {Shared.translate(
          "%{count} held",
          count: @count
        )}</span>
      </span>
    </button>
    """
  end

  defp counted?(count), do: is_integer(count) and count > 0

  @doc """
  Price cells in a row that wraps, with a caption.

      <.price_cell_group label="Condition">
        <.price_cell label="NM" price="$42" selected phx-click="pick" phx-value-id="1" />
        <.price_cell label="LP" price="$35" phx-click="pick" phx-value-id="2" />
      </.price_cell_group>
  """
  attr(:label, :string, default: nil, doc: "Caption above the row, and the name of the group.")
  attr(:class, :any, default: nil, doc: "Extra classes on the group.")
  attr(:rest, :global, doc: "Any other HTML attribute of the group.")
  slot(:inner_block, required: true, doc: "The `price_cell/1`s.")

  def price_cell_group(assigns) do
    ~H"""
    <div class={Class.merge(["lui-price-group", @class])} {@rest}>
      <p :if={@label} class="lui-price-caption">{@label}</p>
      <div class="lui-price-row" role="group" aria-label={@label}>
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end
end
