defmodule LanternUI.Components.Badge do
  @moduledoc """
  `badge/1` shows a short status or count.

  Every color works with every variant, as on `button/1`.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  A status or a count in a pill. The word has to say what the color says.

      <.badge color="success">Active</.badge>
      <.badge color="danger" variant="solid" size="sm" count>3</.badge>

  It stays on one line. Put text of unknown length in a `span`, and it ends in "…" when there
  is no room:

      <.badge><span>{@plan.name}</span></.badge>
  """
  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral primary accent info success warning danger promo),
    doc: "What it means."
  )

  attr(:variant, :string,
    default: "soft",
    values: ~w(soft solid outline),
    doc: "`soft` in lists, `solid` for the one that matters, `outline` for tags."
  )

  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "18, 20 or 24px high.")
  attr(:count, :boolean, default: false, doc: "It holds a number: one digit is a circle.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "Text, an icon or both.")

  def badge(assigns) do
    ~H"""
    <span
      class={Class.merge(["lui-badge", @class])}
      data-color={@color || "neutral"}
      data-variant={@variant || "soft"}
      data-size={@size || "md"}
      data-count={@count}
      {@rest}
    >
      {render_slot(@inner_block)}
    </span>
    """
  end
end
