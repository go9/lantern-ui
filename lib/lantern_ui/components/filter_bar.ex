defmodule LanternUI.Components.FilterBar do
  @moduledoc """
  `filter_bar/1` shows a chip for every filter that is on, and one button that adds more.

  For the filters of a `data_table/1` use its `:filter` slot, which with `filter_picker` looks like this
  one, and for a few states with a count
  `tabs_list/1` or `funnel_line/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Button
  import LanternUI.Components.Icon
  import LanternUI.Components.Popover

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  The button opens a searchable list of the filters, and then the values of the chosen one.

      <.filter_bar on_change="filter">
        <:filter key="status" label="Status" options={["Open", "Closed"]} value={@status} multiple />
        <:filter key="owner" label="Owner" options={[{"Mira", 1}, {"Jo", 2}]} value={@owner} />
      </.filter_bar>

  A press on a value sends `%{"key" => key, "value" => value}`: put the value in, or take it out
  when it was there. The × of a chip sends the `value` `""`. Keep the filters in the address, so
  that people can share the page:

      def handle_event("filter", %{"key" => key, "value" => value}, socket) do
        {:noreply, push_patch(socket, to: ~p"/tickets?\#{toggle(socket.assigns.params, key, value)}")}
      end

  An option can have a `count`, and `:icon` draws something in front of the options of a filter:

      <.filter_bar on_change="filter">
        <:filter
          key="label"
          label="Label"
          options={[%{label: "Bug", value: "bug", count: 12}]}
          value={["bug"]}
          multiple
        />
        <:icon :let={option} key="label"><.avatar initials={option.label} size="xs" /></:icon>
      </.filter_bar>

  With `chips={false}` only the button is left, for a page that shows elsewhere what is on. The
  `:footer` is below the list of filters, for a switch that belongs to the view.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")

  attr(:on_change, :any,
    required: true,
    doc:
      "Event or `JS` command. It gets `key` and `value`. Or a function from both to a `JS` command."
  )

  attr(:label, :string, default: nil, doc: "The text of the button. \"Filter\" without it.")
  attr(:chips, :boolean, default: true, doc: "A chip for every filter that is on.")

  attr(:variant, :string,
    default: "ghost",
    values: ~w(ghost outline),
    doc: "Look of the button. `outline` beside other buttons with a line around them."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes. `phx-target` is where `on_change` goes.")

  slot :filter, required: true, doc: "Something to filter by." do
    attr(:key, :string, required: true, doc: "What the event calls it.")
    attr(:label, :string, required: true, doc: "Its name.")

    attr(:options, :list,
      required: true,
      doc: "Values, `{label, value}` tuples or maps with `label`, `value` and maybe a `count`."
    )

    attr(:value, :any, doc: "The chosen value, or a list of them. It has a chip then.")
    attr(:multiple, :boolean, doc: "People can choose several. The list stays open.")
    attr(:hidden, :boolean, doc: "Not in the list of filters. Its chip still shows.")
  end

  slot :icon,
    doc:
      "In front of the options of one filter. Gets the option with `:let`, its `value` as text." do
    attr(:key, :string, required: true, doc: "The filter.")
  end

  slot(:footer, doc: "Below the list of filters, such as a `switch` for how the rows look.")

  def filter_bar(assigns) do
    assigns =
      assigns
      |> Shared.put_defaults(__MODULE__, :filter_bar)
      |> Shared.put_id(assigns.id, "filter-bar")
      |> assign(:filter, Enum.map(assigns.filter, &filter/1))

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-filter-bar", @class])}
      phx-hook="LanternFilterBar"
      {@rest}
    >
      <span :for={filter <- @filter} :if={@chips && filter.chosen != ""} class="lui-filter-bar-chip">
        <span>{filter.label}</span>
        <b>{filter.chosen}</b>
        <button
          type="button"
          data-part="remove"
          aria-label={Shared.translate("Remove filter: %{label}", label: filter.label)}
          phx-click={change(@on_change, filter.key, "")}
          phx-target={@rest[:"phx-target"]}
          phx-value-key={filter.key}
          value=""
        >
          <.icon name="x-mark" />
        </button>
      </span>
      <.popover
        :if={Enum.any?(@filter, &(!&1[:hidden]))}
        id={"#{@id}-add"}
        class="lui-filter-bar-panel"
      >
        <.button size="sm" variant={@variant}>
          <.icon name="funnel" /> {@label || Shared.translate("Filter")}
        </.button>
        <:content>
          <div class="lui-filter-bar-field">
            <button type="button" data-part="back" aria-label={Shared.translate("All filters")} hidden>
              <.icon name="chevron-left" />
            </button>
            <%!-- No patch changes what is typed here, and with an empty `form` it belongs to none. --%>
            <div id={"#{@id}-field"} phx-update="ignore">
              <input
                type="text"
                form=""
                class="lui-command-input"
                role="combobox"
                aria-expanded="true"
                aria-autocomplete="list"
                aria-controls={"#{@id}-list"}
                aria-label={Shared.translate("Add filter")}
                placeholder={Shared.translate("Add filter…")}
                autocomplete="off"
                spellcheck="false"
              />
            </div>
          </div>
          <div
            id={"#{@id}-list"}
            class="lui-command-list"
            role="listbox"
            aria-label={@label || Shared.translate("Filter")}
            aria-multiselectable={Enum.any?(@filter, & &1[:multiple]) && "true"}
          >
            <%= for filter <- @filter, !filter[:hidden] do %>
              <button
                id={"#{@id}-#{filter.key}"}
                type="button"
                class="lui-command-item"
                role="option"
                aria-selected="false"
                tabindex="-1"
                data-open={filter.key}
                data-placeholder={
                  Shared.translate("Filter by %{label}…", label: String.downcase(filter.label))
                }
              >
                <span class="lui-command-item-label">{filter.label}</span>
                <.icon name="chevron-right" />
              </button>
              <button
                :for={option <- filter.options}
                id={"#{@id}-#{filter.key}-#{option.value}"}
                type="button"
                class="lui-command-item"
                role="option"
                aria-selected={to_string(option.selected)}
                tabindex="-1"
                hidden
                data-of={filter.key}
                data-close={!filter[:multiple]}
                phx-click={change(@on_change, filter.key, option.value)}
                phx-target={@rest[:"phx-target"]}
                phx-value-key={filter.key}
                value={option.value}
              >
                <%= for icon <- @icon, icon.key == filter.key do %>
                  {render_slot(icon, option)}
                <% end %>
                <span class="lui-command-item-label">{option.label}</span>
                <span :if={option[:count]} class="lui-filter-bar-count">{option.count}</span>
                <.icon :if={option.selected} name="check" />
              </button>
            <% end %>
          </div>
          <p class="lui-command-empty" data-part="empty" role="status" hidden>
            {Shared.translate("No results")}
          </p>
          <div :if={@footer != []} class="lui-filter-bar-footer">{render_slot(@footer)}</div>
        </:content>
      </.popover>
    </div>
    """
  end

  defp change(fun, key, value) when is_function(fun, 2), do: fun.(key, value)
  defp change(event, _key, _value), do: event

  # A value that no option has still filters the page, so its chip shows the value.
  defp filter(%{options: options} = filter) do
    values = filter[:value] |> List.wrap() |> Enum.map(&to_string/1) |> Enum.reject(&(&1 == ""))

    options =
      for o <- options, do: o |> option() |> then(&Map.put(&1, :selected, &1.value in values))

    labels = Map.new(options, &{&1.value, &1.label})

    Map.merge(filter, %{
      options: options,
      chosen: Enum.map_join(values, ", ", &(labels[&1] || &1))
    })
  end

  defp option(%{value: value} = option), do: %{option | value: to_string(value)}
  defp option({label, value}), do: %{label: label, value: to_string(value)}
  defp option(value), do: option({to_string(value), value})
end
