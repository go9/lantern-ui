defmodule LanternUI.Components.Prose do
  @moduledoc """
  `prose/1` gives running text its look: headings, lists, quotes, code and tables that come as
  plain HTML, such as rendered Markdown.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.CopyButton
  alias LanternUI.Shared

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

  @doc """
  A code example with a language and a button that copies the original text.

      <.prose_code language="SQL" code="SELECT count(*) FROM orders;" />

  The body can be a highlighted `pre` or a diff. It is a normal HEEx slot: pass only
  safe markup. Give a scrollable `pre` `tabindex="0"` for keyboard access.
  `code` is still what the button copies. For numbered lines or a comparison
  of two files, use `LanternUI.Agent.CodeBlock.code_block/1`.

      <.prose_code language="diff" code={@patch}>
        <.diff_viewer patch={@patch} />
      </.prose_code>
  """
  attr(:id, :string, default: nil, doc: "Element id. Generated when omitted.")
  attr(:language, :string, default: nil, doc: "Name above the example. Defaults to Code.")
  attr(:code, :string, required: true, doc: "Original text for display and copying.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, doc: "A highlighted pre or a diff in place of the plain code.")

  def prose_code(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "prose-code")

    ~H"""
    <figure id={@id} class={Class.merge(["lui-prose-code", @class])} {@rest}>
      <figcaption>
        <span>{@language || Shared.translate("Code")}</span>
        <CopyButton.copy_button id={"#{@id}-copy"} value={@code} size="xs">
          {Shared.translate("Copy")}
        </CopyButton.copy_button>
      </figcaption>
      <div class="lui-prose-code-body">
        <%= if @inner_block == [] do %>
          <pre tabindex="0"><code>{@code}</code></pre>
        <% else %>
          {render_slot(@inner_block)}
        <% end %>
      </div>
    </figure>
    """
  end

  @doc """
  A table in running text. It scrolls sideways without widening the page.
  Use `table/1` or `data_table/1` for a list of records.

      <.prose_table label="Delivery times">
        <table>
          <thead><tr><th>Service</th><th>Days</th></tr></thead>
          <tbody><tr><td>Standard</td><td>3</td></tr></tbody>
        </table>
      </.prose_table>
  """
  attr(:label, :string, default: nil, doc: "Accessible name for the scroll region.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "A complete HTML table.")

  def prose_table(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-prose-table", @class])}
      role="region"
      aria-label={@label || Shared.translate("Table")}
      tabindex="0"
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end
end
