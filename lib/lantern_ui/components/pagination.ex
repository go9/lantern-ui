defmodule LanternUI.Components.Pagination do
  @moduledoc """
  `pagination/1` is the bar under a paged list: the result count, a page size menu and
  the pager. Every control is a patch link, so the page lives in the address and the
  component needs no JavaScript of its own.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @sizes [10, 25, 50, 100]

  @doc """
  The count, page size menu and pager of a paged list. `patch_fn` gets `%{page: n}`,
  or `%{page: 1, page_size: n}` from the menu, and returns the path to patch to.
  On a phone the page numbers become "3 of 20".

      <.pagination meta={@meta} patch_fn={&"/orders?\#{URI.encode_query(&1)}"} />

  For a short list, `simple` has only Previous, "Page 2 of 5" and Next. It shows nothing while
  there is one page:

      <.pagination variant="simple" meta={%{current_page: 2, total_pages: 5}} patch_fn={&"/calls?page=\#{&1.page}"} />
  """
  attr(:meta, :map,
    required: true,
    doc:
      "A `Flop.Meta`, or a map with `current_page`, `total_pages`, `page_size` and `total_count`. " <>
        "No count hides the count; no page size hides the menu."
  )

  attr(:patch_fn, :any, required: true, doc: "Builds the path for a page or page size.")

  attr(:variant, :string,
    default: "numbers",
    values: ~w(numbers simple),
    doc: "`simple` is Previous and Next as words, without the count, the numbers and the menu."
  )

  attr(:id, :string, default: nil, doc: "Element id. The page size menu gets `<id>-size`.")

  attr(:page_size_options, :list, default: @sizes, doc: "Choices in the page size menu.")

  attr(:count_label, :any,
    default: nil,
    doc:
      "Text of the count, with `%{count}`, such as `{\"1 order\", \"%{count} orders\"}`. Without it: `%{count} results`."
  )

  attr(:show_page_size, :boolean, default: true, doc: "Show the page size menu.")
  attr(:sibling_count, :integer, default: 1, doc: "Page numbers on each side of the current one.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  def pagination(assigns) do
    total = max(Map.get(assigns.meta, :total_pages) || 1, 1)
    page = (Map.get(assigns.meta, :current_page) || 1) |> max(1) |> min(total)

    assigns =
      assign(assigns,
        page: page,
        total: total,
        pages: window(page, total, assigns.sibling_count || 1),
        sizes: assigns.page_size_options || @sizes,
        page_size: Map.get(assigns.meta, :page_size),
        total_count: Map.get(assigns.meta, :total_count)
      )

    if assigns.variant == "simple", do: simple(assigns), else: numbers(assigns)
  end

  defp simple(assigns) do
    ~H"""
    <nav
      :if={@total > 1}
      id={@id}
      class={Class.merge(["lui-pagination", @class])}
      data-variant="simple"
      aria-label={Shared.translate("Pagination")}
      {@rest}
    >
      <.pg_link patch={@patch_fn.(%{page: max(@page - 1, 1)})} disabled={@page == 1} words>
        {Shared.translate("Previous")}
      </.pg_link>
      <span class="lui-pagination-count">
        {Shared.translate("Page %{page} of %{total}", page: @page, total: @total)}
      </span>
      <.pg_link patch={@patch_fn.(%{page: min(@page + 1, @total)})} disabled={@page == @total} words>
        {Shared.translate("Next")}
      </.pg_link>
    </nav>
    """
  end

  defp numbers(assigns) do
    ~H"""
    <nav
      id={@id}
      class={Class.merge(["lui-pagination", @class])}
      aria-label={Shared.translate("Pagination")}
      {@rest}
    >
      <span :if={@total_count} class="lui-pagination-count">
        {Shared.translate(@count_label || {"1 result", "%{count} results"}, count: @total_count)}
      </span>

      <Dropdown.dropdown
        :if={@show_page_size != false && @page_size}
        id={@id && "#{@id}-size"}
        placement="top-end"
      >
        <:toggle>
          <button type="button" class="lui-pg lui-pg-size">
            {Shared.translate("%{count} / page", count: @page_size)}
            <Icon.icon name="chevron-up-down" />
          </button>
        </:toggle>
        <%!-- Each entry holds all it shows, so another page does not send these links again. --%>
        <Dropdown.dropdown_link
          :for={{size, path, selected} <- sizes(@sizes, @page_size, @patch_fn)}
          patch={path}
          aria-current={selected && "true"}
          data-selected={selected}
        >
          {Shared.translate("%{count} / page", count: size)}
        </Dropdown.dropdown_link>
      </Dropdown.dropdown>

      <div class="lui-pager">
        <.pg_link
          patch={@patch_fn.(%{page: max(@page - 1, 1)})}
          disabled={@page == 1}
          label={Shared.translate("Previous page")}
        >
          <Icon.icon name="chevron-left" />
        </.pg_link>
        <%!-- The numbers sit in their own box, so prev and next keep their place (and
              focus) when the window changes. --%>
        <span
          class="lui-pages"
          data-short={Shared.translate("%{page} of %{total}", page: @page, total: @total)}
        >
          <%= for p <- @pages do %>
            <span :if={p == :gap} class="lui-pg-gap" aria-hidden="true">…</span>
            <.link
              :if={p != :gap}
              patch={@patch_fn.(%{page: p})}
              class={Class.merge(["lui-pg", p == @page && "lui-pg-current"])}
              aria-current={if p == @page, do: "page"}
            >
              {p}
            </.link>
          <% end %>
        </span>
        <.pg_link
          patch={@patch_fn.(%{page: min(@page + 1, @total)})}
          disabled={@page == @total}
          label={Shared.translate("Next page")}
        >
          <Icon.icon name="chevron-right" />
        </.pg_link>
      </div>
    </nav>
    """
  end

  attr(:patch, :string, required: true, doc: "Path of the page it goes to.")
  attr(:disabled, :boolean, required: true, doc: "True on the first or last page.")
  attr(:label, :string, default: nil, doc: "Accessible name of an icon.")
  attr(:words, :boolean, default: false, doc: "It holds words, so it looks like a button.")
  slot(:inner_block, required: true, doc: "The icon or the words.")

  # One element in both states, so keyboard focus survives the patch that disables it.
  # A disabled one points at the page already shown.
  defp pg_link(assigns) do
    ~H"""
    <.link
      patch={@patch}
      class={Class.merge([if(@words, do: "lui-btn", else: "lui-pg"), @disabled && "lui-pg-disabled"])}
      data-variant={@words && "outline"}
      data-size={@words && "sm"}
      aria-label={@label}
      aria-disabled={@disabled && "true"}
      tabindex={@disabled && "-1"}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  defp sizes(sizes, current, patch_fn),
    do: for(size <- sizes, do: {size, patch_fn.(%{page: 1, page_size: size}), size == current})

  @doc false
  # Page window with :gap markers: 1 … (page±sibling_count) … total.
  def window(page, total, sib) do
    ([1] ++ Enum.to_list(max(page - sib, 1)..min(page + sib, total)) ++ [total])
    |> Enum.filter(&(&1 in 1..total))
    |> Enum.uniq()
    |> Enum.sort()
    |> insert_gaps()
  end

  defp insert_gaps([a, b | rest]) when b - a > 1, do: [a, :gap | insert_gaps([b | rest])]
  defp insert_gaps([a | rest]), do: [a | insert_gaps(rest)]
  defp insert_gaps([]), do: []
end
