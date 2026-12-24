defmodule LanternUI.Components.Toc do
  @moduledoc """
  `toc/1` puts the headings of a long page beside its text, and marks the one people are reading.

  For links to other pages use `navlist/1`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Put the title of the page and its text inside. Each `:item` names a heading by its `id`:

      <.toc>
        <:title><h1>Returns</h1></:title>
        <:item :for={{id, title} <- @headings} for={id}>{title}</:item>
        <.prose>{Phoenix.HTML.raw(@body_html)}</.prose>
      </.toc>

  The list stands beside the title and stays in that place while people scroll. Where there is no
  room for it, as on a phone, it is one closed row between the title and the text.

  With a header that stays at the top of the page, say how high it is, and a jump stops below it.
  The list stays below it too:

      html { scroll-padding-top: 5rem; }
  """
  attr(:label, :string, default: nil, doc: "Title of the list. Without it: `On this page`.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :item, doc: "A heading, in the order of the page. Without any there is no list." do
    attr(:for, :string, required: true, doc: "The `id` of the heading.")
  end

  slot(:title,
    doc: "The title of the page and what belongs to it, such as the author and the day."
  )

  slot(:inner_block, required: true, doc: "The text with the headings.")

  def toc(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "toc")
      |> assign(:label, assigns.label || Shared.translate("On this page"))

    ~H"""
    <div id={@id} class={Class.merge(["lui-toc", @class])} phx-hook="LanternToc" {@rest}>
      <div class="lui-toc-columns">
        <div :if={@title != []} class="lui-toc-head">{render_slot(@title)}</div>
        <nav :if={@item != []} class="lui-toc-nav" aria-label={@label}>
          <p class="lui-toc-title" aria-hidden="true">{@label}</p>
          <details class="lui-toc-list" phx-mounted={JS.ignore_attributes("open")}>
            <summary>{@label}<Icon.icon name="chevron-down" /></summary>
            <%!-- The hook moves the mark, so a patch leaves it alone. --%>
            <div id={"#{@id}-mark"} class="lui-toc-mark" phx-update="ignore"></div>
            <ol>
              <li :for={item <- @item}><a href={"##{item.for}"}>{render_slot(item)}</a></li>
            </ol>
          </details>
        </nav>
        <div class="lui-toc-text">{render_slot(@inner_block)}</div>
      </div>
    </div>
    """
  end
end
