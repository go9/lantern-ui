defmodule LanternUI.Components.Prose do
  @moduledoc """
  `prose/1` gives running text its look: headings, lists, quotes, code and tables that come as
  plain HTML, such as rendered Markdown.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  Put the HTML inside:

      <.prose>
        <h2>Returns</h2>
        <p>Send it back within <strong>30 days</strong>.</p>
        <ul><li>Unused</li><li>With the receipt</li></ul>
      </.prose>

  It does not turn Markdown into HTML and does not clean it. Do both before you put the text in
  with `Phoenix.HTML.raw/1`:

      <.prose size="sm">{Phoenix.HTML.raw(@comment.body_html)}</.prose>
  """
  attr(:size, :string,
    default: "md",
    values: ~w(sm md),
    doc: "`sm` for comments and side panels."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The HTML.")

  def prose(assigns) do
    ~H"""
    <div class={Class.merge(["lui-prose", @class])} data-size={@size || "md"} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
