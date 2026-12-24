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

  Instructions that people follow one by one can have their numbers on a line. Say so on the
  list; every other numbered list stays plain:

      <.prose>
        <ol data-steps>
          <li><h3>Connect the printer</h3><p>Plug it in and turn it on.</p></li>
          <li><h3>Print a test page</h3><p>Hold the button for three seconds.</p></li>
        </ol>
      </.prose>

  How far something is, is `LanternUI.Components.Steps.steps/1`.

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
