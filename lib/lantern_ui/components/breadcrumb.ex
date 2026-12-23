defmodule LanternUI.Components.Breadcrumb do
  @moduledoc """
  `breadcrumb/1` shows where a page sits: the steps above it, then the page itself.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  The trail to the current page. The last step is the page people are on, so it is
  not a link. `home` adds a house icon in front.

      <.breadcrumb
        home="/"
        items={[%{label: "Acme", path: "/o/acme"}, %{label: "Tickets", path: nil}]}
      />

  Use the slot when a step runs an event, or needs `patch` or `href`:

      <.breadcrumb aria_label="Folder">
        <:item phx-click="open" phx-value-prefix="photos/">photos</:item>
        <:item>2026</:item>
      </.breadcrumb>
  """
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:items, :list,
    default: [],
    doc: "`%{label: ..., path: ... | nil}` maps, as an alternative to the `:item` slot."
  )

  attr(:home, :string,
    default: nil,
    doc: "When set, renders a leading home-icon crumb linking here (product chrome)."
  )

  attr(:home_label, :string,
    default: "Home",
    doc: "Accessible name for the `home` crumb. Screen readers hear this; it is not drawn."
  )

  attr(:home_title, :string,
    default: nil,
    doc: "Tooltip (native `title`) for the `home` crumb. Omitted when nil."
  )

  attr(:separator, :string,
    default: nil,
    doc: "Optional text separator between items. Default is a chevron icon."
  )

  attr(:aria_label, :string, default: "Breadcrumb", doc: "Accessible name for the nav landmark.")
  attr(:rest, :global, doc: "Arbitrary HTML/phx-* attributes passed through.")

  slot :item, doc: "One path segment; link, button, or current page." do
    attr(:current, :boolean,
      doc: "Marks an earlier step as the current page; the last always is."
    )

    attr(:navigate, :string, doc: "LiveView navigate target for this segment.")
    attr(:patch, :string, doc: "LiveView patch target for this segment.")
    attr(:href, :string, doc: "External or full-page href for this segment.")
    attr(:"phx-click", :string, doc: "LiveView click event when rendering as a button.")
    attr(:"phx-value-prefix", :string, doc: "Optional phx-value-prefix for the click event.")
    attr(:"phx-target", :any, doc: "LiveView target for the click event.")
  end

  def breadcrumb(assigns) do
    assigns = assign(assigns, :items, assigns.items || [])

    ~H"""
    <nav
      class={Class.merge(["lui-breadcrumb", @class])}
      aria-label={@aria_label || "Breadcrumb"}
      {@rest}
    >
      <ol class="lui-breadcrumb-list" role="list">
        <li :if={@home} class="lui-breadcrumb-item lui-breadcrumb-item-home">
          <.link
            navigate={@home}
            class="lui-breadcrumb-home"
            aria-label={@home_label || "Home"}
            title={@home_title}
          >
            <.home_icon />
          </.link>
        </li>

        <%= if @item != [] do %>
          <li :for={{item, i} <- Enum.with_index(@item)} class="lui-breadcrumb-item">
            <.sep :if={i > 0 or @home} separator={@separator} />
            <%= cond do %>
              <% item[:current] || i == length(@item) - 1 -> %>
                <span class="lui-breadcrumb-current" aria-current="page">{render_slot(item)}</span>
              <% item[:navigate] || item[:patch] || item[:href] -> %>
                <.link
                  class="lui-breadcrumb-link"
                  navigate={item[:navigate]}
                  patch={item[:patch]}
                  href={item[:href]}
                >
                  {render_slot(item)}
                </.link>
              <% true -> %>
                <button
                  type="button"
                  class="lui-breadcrumb-link"
                  phx-click={item[:"phx-click"]}
                  phx-value-prefix={item[:"phx-value-prefix"]}
                  phx-target={item[:"phx-target"]}
                >
                  {render_slot(item)}
                </button>
            <% end %>
          </li>
        <% else %>
          <li :for={{item, i} <- Enum.with_index(@items)} class="lui-breadcrumb-item">
            <.sep :if={i > 0 or @home} separator={@separator} />
            <%= cond do %>
              <% i == length(@items) - 1 -> %>
                <span class="lui-breadcrumb-current" aria-current="page">{item_label(item)}</span>
              <% item_path(item) -> %>
                <.link class="lui-breadcrumb-link" navigate={item_path(item)}>
                  {item_label(item)}
                </.link>
              <% true -> %>
                <span class="lui-breadcrumb-link">{item_label(item)}</span>
            <% end %>
          </li>
        <% end %>
      </ol>
    </nav>
    """
  end

  attr(:separator, :string, default: nil)

  defp sep(%{separator: sep} = assigns) when is_binary(sep) and sep != "" do
    ~H"""
    <span class="lui-breadcrumb-sep" aria-hidden="true">{@separator}</span>
    """
  end

  defp sep(assigns) do
    ~H"""
    <span class="lui-breadcrumb-sep" aria-hidden="true"><.chevron_icon /></span>
    """
  end

  defp home_icon(assigns) do
    ~H"""
    <svg
      class="lui-breadcrumb-icon lui-breadcrumb-home-icon"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="1.5"
      aria-hidden="true"
    >
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        d="m2.25 12 8.954-8.955c.44-.439 1.152-.439 1.591 0L21.75 12M4.5 9.75v10.125c0 .621.504 1.125 1.125 1.125H9.75v-4.875c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125V21h4.125c.621 0 1.125-.504 1.125-1.125V9.75M8.25 21h8.25"
      />
    </svg>
    """
  end

  defp chevron_icon(assigns) do
    ~H"""
    <svg
      class="lui-breadcrumb-icon lui-breadcrumb-chevron"
      viewBox="0 0 20 20"
      fill="currentColor"
      aria-hidden="true"
    >
      <path
        fill-rule="evenodd"
        d="M8.22 5.22a.75.75 0 0 1 1.06 0l4.25 4.25a.75.75 0 0 1 0 1.06l-4.25 4.25a.75.75 0 0 1-1.06-1.06L11.94 10 8.22 6.28a.75.75 0 0 1 0-1.06Z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp item_label(item), do: item[:label] || item["label"] || ""
  defp item_path(item), do: item[:path] || item["path"]
end
