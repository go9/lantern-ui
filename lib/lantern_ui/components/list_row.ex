defmodule LanternUI.Components.ListRow do
  @moduledoc """
  `list_row/1` is one dense line of a list: leading glyph, muted id, title, meta, trailing
  column. The whole row is a link, a button or plain content.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  A row is a link with `navigate`, `patch` or `href`, a button with `phx-click`, and a plain
  `div` without them.

      <.list_row identifier="#241" title="Export times out" navigate="/tickets/241">
        <:leading><.status_glyph status="in_progress" /></:leading>
        <:meta><.badge size="sm">api</.badge></:meta>
        <:trailing>24 Dec</:trailing>
      </.list_row>

  `selected` marks the open row, `subtitle` adds a second line and `parent` says where the
  item belongs:

      <.list_row title="Priya Shah" subtitle="priya@example.com" selected phx-click="open" />
      <.list_row parent="Billing" title="Retry failed refunds" />

  A linked or clickable row is one control. Do not put other controls inside a `phx-click`
  row: a button cannot hold a button.
  """
  attr(:title, :string, required: true, doc: "Primary line. It ends in … when too long.")
  attr(:identifier, :string, default: nil, doc: "Muted mono id before the title, such as `#241`.")
  attr(:parent, :string, default: nil, doc: "Shown muted before the title, followed by ›.")
  attr(:subtitle, :string, default: nil, doc: "Second line under the title.")
  attr(:selected, :boolean, default: false, doc: "Tints the row and sets `aria-current`.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(download target rel name value),
    doc: "HTML and `phx-*` attributes for the row."
  )

  slot(:leading, doc: "Glyph or avatar before the id.")
  slot(:meta, doc: "Tags or counts before the trailing column.")
  slot(:trailing, doc: "Last column, such as a date or an assignee.")

  def list_row(assigns) do
    link? = !!(assigns.navigate || assigns.patch || assigns.href)

    assigns =
      assigns
      |> assign(:link?, link?)
      |> assign(:button?, !link? && !!assigns.rest[:"phx-click"])
      |> assign(:class, Class.merge(["lui-list-row", assigns.class]))

    ~H"""
    <.link
      :if={@link?}
      class={@class}
      data-selected={@selected || nil}
      data-lines={@subtitle && "2"}
      aria-current={@selected && "true"}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      {@rest}
    >
      {content(assigns)}
    </.link>
    <button
      :if={@button?}
      type="button"
      class={@class}
      data-selected={@selected || nil}
      data-lines={@subtitle && "2"}
      aria-current={@selected && "true"}
      {@rest}
    >
      {content(assigns)}
    </button>
    <div
      :if={!@link? && !@button?}
      class={@class}
      data-selected={@selected || nil}
      data-lines={@subtitle && "2"}
      aria-current={@selected && "true"}
      {@rest}
    >
      {content(assigns)}
    </div>
    """
  end

  defp content(assigns) do
    ~H"""
    <span :if={@leading != []} class="lui-list-row-leading">{render_slot(@leading)}</span>
    <span :if={@identifier} class="lui-list-row-id">{@identifier}</span>
    <span class="lui-list-row-title">
      <span class="lui-list-row-line">
        <span :if={@parent} class="lui-list-row-parent">{@parent} ›</span>
        <span class="lui-list-row-name">{@title}</span>
      </span>
      <span :if={@subtitle} class="lui-list-row-subtitle">{@subtitle}</span>
    </span>
    <span :if={@meta != []} class="lui-list-row-meta">{render_slot(@meta)}</span>
    <span :if={@trailing != []} class="lui-list-row-trailing">{render_slot(@trailing)}</span>
    """
  end
end
