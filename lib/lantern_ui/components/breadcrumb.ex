defmodule LanternUI.Components.Breadcrumb do
  @moduledoc """
  `breadcrumb/1` shows where a page sits: the steps above it, then the page itself.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Popover
  alias LanternUI.Shared

  @doc """
  The trail to the current page. The last step is the page people are on, so it is
  not a link. `home` adds a house icon in front. Of more than four steps, the middle
  ones move into a "…" menu.

      <.breadcrumb
        home="/"
        items={[%{label: "Acme", path: "/o/acme"}, %{label: "Tickets", path: nil}]}
      />

  Use the slot when a step runs an event, or needs `patch` or `href`:

      <.breadcrumb aria_label="Folder">
        <:item phx-click="open" phx-value-prefix="photos/">photos</:item>
        <:item>2026</:item>
      </.breadcrumb>

  A step can also switch to another one of its kind: a `:menu` puts a small button beside the
  step with that `name`, and opens what it holds in a `popover/1`. A step with a menu stays
  outside the "…". The panel's id is that of the breadcrumb and the name, so
  after a choice that stays on this page `LanternUI.close(socket, "trail-org")` closes it.

      <.breadcrumb id="trail">
        <:item name="org" navigate="/o/acme">Acme</:item>
        <:item>Tickets</:item>
        <:menu for="org" label="Switch organization: Acme">
          <.list_rows label="Organizations" size="sm">
            <.list_row title="Globex" navigate="/o/globex" />
          </.list_rows>
        </:menu>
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
    default: nil,
    doc: "Name of the `home` step for screen readers. Without it: `Home`."
  )

  attr(:home_title, :string,
    default: nil,
    doc: "Tooltip (native `title`) for the `home` crumb. Omitted when nil."
  )

  attr(:separator, :string,
    default: nil,
    doc: "Optional text separator between items. Default is a chevron icon."
  )

  attr(:aria_label, :string,
    default: nil,
    doc: "Accessible name for the nav landmark. Without it: `Breadcrumb`."
  )

  attr(:rest, :global, doc: "Arbitrary HTML/phx-* attributes passed through.")

  slot :item, doc: "One path segment; link, button, or current page." do
    attr(:name, :string, doc: "What a `:menu` calls this step.")
    attr(:current, :boolean, doc: "Marks another step than the last as the current page.")

    attr(:navigate, :string, doc: "LiveView navigate target for this segment.")
    attr(:patch, :string, doc: "LiveView patch target for this segment.")
    attr(:href, :string, doc: "External or full-page href for this segment.")
    attr(:"phx-click", :string, doc: "LiveView click event when rendering as a button.")
    attr(:"phx-value-prefix", :string, doc: "Optional phx-value-prefix for the click event.")
    attr(:"phx-target", :any, doc: "LiveView target for the click event.")
  end

  slot :menu, doc: "What the button beside a step opens. With an `id` on the breadcrumb." do
    attr(:for, :string, required: true, doc: "The `name` of the step.")
    attr(:label, :string, required: true, doc: "Name of the button: what it switches, from what.")
    attr(:class, :any, doc: "Extra classes on the panel.")
  end

  def breadcrumb(assigns) do
    steps =
      if assigns.item != [] do
        assigns.item
      else
        for item <- assigns.items || [], do: %{label: item_label(item), navigate: item_path(item)}
      end

    for menu <- assigns.menu, not Enum.any?(steps, &(&1[:name] == menu.for)) do
      raise ArgumentError, "breadcrumb: no step has the name #{inspect(menu.for)} of a :menu"
    end

    current = Enum.find_index(steps, & &1[:current]) || length(steps) - 1

    steps =
      for {step, i} <- Enum.with_index(steps),
          do:
            Map.merge(step, %{
              current: i == current,
              first: i == 0 && !assigns.home,
              menu: step[:name] && Enum.find(assigns.menu, &(&1.for == step.name))
            })

    # In front stay the first step and all up to the last one with a menu.
    last_menu =
      steps
      |> Enum.drop(-2)
      |> Enum.with_index(1)
      |> Enum.filter(&elem(&1, 0).menu)
      |> List.last()

    lead = if last_menu, do: elem(last_menu, 1), else: 1

    {first, folded, last} =
      if length(steps) > max(4, lead + 2),
        do: {Enum.take(steps, lead), Enum.slice(steps, lead..-3//1), Enum.take(steps, -2)},
        else: {steps, [], []}

    assigns = assign(assigns, first: first, folded: folded, last: last)

    ~H"""
    <nav
      class={Class.merge(["lui-breadcrumb", @class])}
      aria-label={@aria_label || Shared.translate("Breadcrumb")}
      {@rest}
    >
      <ol class="lui-breadcrumb-list" role="list">
        <li :if={@home} class="lui-breadcrumb-item lui-breadcrumb-item-home">
          <.link
            navigate={@home}
            class="lui-breadcrumb-home"
            aria-label={@home_label || Shared.translate("Home")}
            title={@home_title}
          >
            <.home_icon />
          </.link>
        </li>
        <.step
          :for={step <- @first}
          step={step}
          separator={@separator}
          id={@rest[:id]}
          item={@item}
          menu={@menu}
        />
        <li :if={@folded != []} class="lui-breadcrumb-item lui-breadcrumb-more">
          <.sep separator={@separator} />
          <Dropdown.dropdown id={@rest[:id] && "#{@rest[:id]}-more"}>
            <:toggle>
              <button
                type="button"
                class="lui-breadcrumb-link"
                aria-label={Shared.translate("More breadcrumbs")}
              >…</button>
            </:toggle>
            <%= for step <- @folded do %>
              <Dropdown.dropdown_link
                :if={link?(step)}
                navigate={step[:navigate]}
                patch={step[:patch]}
                href={step[:href]}
              >
                <.label step={step} item={@item} />
              </Dropdown.dropdown_link>
              <Dropdown.dropdown_button
                :if={!link?(step)}
                disabled={!step[:"phx-click"]}
                aria-current={step.current && "page"}
                phx-click={step[:"phx-click"]}
                phx-value-prefix={step[:"phx-value-prefix"]}
                phx-target={step[:"phx-target"]}
              >
                <.label step={step} item={@item} />
              </Dropdown.dropdown_button>
            <% end %>
          </Dropdown.dropdown>
        </li>
        <.step
          :for={step <- @last}
          step={step}
          separator={@separator}
          id={@rest[:id]}
          item={@item}
          menu={@menu}
        />
      </ol>
    </nav>
    """
  end

  attr(:step, :map, required: true)
  attr(:separator, :string, required: true)
  attr(:id, :string, required: true)
  # Not drawn: LiveView looks up by a slot's own name whether what is inside it changed.
  attr(:item, :list, required: true)
  attr(:menu, :list, required: true)

  defp step(assigns) do
    ~H"""
    <li class="lui-breadcrumb-item">
      <.sep :if={!@step.first} separator={@separator} />
      <%= cond do %>
        <% @step.current -> %>
          <span class="lui-breadcrumb-current" aria-current="page"><.label step={@step} item={@item} /></span>
        <% link?(@step) -> %>
          <.link
            class="lui-breadcrumb-link"
            navigate={@step[:navigate]}
            patch={@step[:patch]}
            href={@step[:href]}
          >
            <.label step={@step} item={@item} />
          </.link>
        <% @step[:"phx-click"] -> %>
          <button
            type="button"
            class="lui-breadcrumb-link"
            phx-click={@step[:"phx-click"]}
            phx-value-prefix={@step[:"phx-value-prefix"]}
            phx-target={@step[:"phx-target"]}
          >
            <.label step={@step} item={@item} />
          </button>
        <% true -> %>
          <span class="lui-breadcrumb-link"><.label step={@step} item={@item} /></span>
      <% end %>
      <Popover.popover
        :if={@step.menu}
        id={@id && "#{@id}-#{@step.name}"}
        class={@step.menu[:class]}
        container_class="lui-breadcrumb-menu"
      >
        <button type="button" class="lui-breadcrumb-switch" aria-label={@step.menu.label}>
          <Icon.icon name="chevron-up-down" />
        </button>
        <:content>{render_slot(@step.menu)}</:content>
      </Popover.popover>
    </li>
    """
  end

  defp link?(step), do: !step.current && (step[:navigate] || step[:patch] || step[:href])

  defp label(%{step: %{label: _}} = assigns), do: ~H"{@step.label}"
  defp label(assigns), do: ~H"{render_slot(@step)}"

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
