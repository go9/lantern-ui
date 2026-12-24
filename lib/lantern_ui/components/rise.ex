defmodule LanternUI.Components.Rise do
  @moduledoc """
  `rise/1` lets something come in: it fades in when the page opens, and rises into place when
  people scroll to it.

  For a page that shows something off. Not for work pages, or for text people came to read. It
  needs no script, and where the browser cannot tie motion to scrolling the content just stands
  there.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
      <.rise><.card>Harbor</.card></.rise>

  In a group, `order` lets each one come a little after the one before:

      <.rise :for={{name, n} <- Enum.with_index(["Harbor", "Tidemark"])} order={n}>
        <.card>{name}</.card>
      </.rise>
  """
  attr(:order, :integer, default: 0, doc: "Place in its group, from 0.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "What comes in.")

  def rise(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-rise", @class])}
      style={"--lui-rise-order: #{min(@order || 0, 8)}"}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end
end
