defmodule LanternUI.Agent.FilterTable do
  @moduledoc """
  `filter_table/1` is a small table with a chip for each status above it. The chosen chip
  leaves only its rows, and the others fold away.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.EmptyState
  alias LanternUI.Shared

  @doc """
  Each row is a map or a struct with an `id` and a `status`. A `:filter` names one status:

      <.filter_table label="Tasks" rows={@tasks} value={@status} on_change="filter">
        <:filter value="todo" color="warning">To do</:filter>
        <:filter value="done" color="success">Done</:filter>
        <:col :let={task} label="Task" width="1.3fr">{task.name}</:col>
        <:col label="Status" />
      </.filter_table>

  The event gets the `status`, empty for All:

      def handle_event("filter", %{"status" => status}, socket),
        do: {:noreply, assign(socket, status: status)}

  A column without content shows the status of the row as a tag in the color of its filter.

  Give it all rows, so that it can fold them. If you load only the rows of one status, set
  the `count` of each filter yourself.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:label, :string, required: true, doc: "What the rows are, for screen readers.")
  attr(:rows, :list, required: true, doc: "Maps or structs with `id` and `status`.")

  attr(:value, :string,
    default: nil,
    doc: "The status that shows. All rows without it, or when it is empty."
  )

  attr(:on_change, :any,
    required: true,
    doc: "Event or `JS` command for a click on a chip. It gets the `status`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :filter, required: true, doc: "One status. Its content is the name." do
    attr(:value, :string, required: true, doc: "The status as the rows have it.")

    attr(:color, :any,
      doc: "A color of Lantern, `cyan`, or 1 to 6 from its charts, for the dot and the tag."
    )

    attr(:count, :integer, doc: "How many rows have it. Counted from the rows without it.")
  end

  slot :col, required: true, doc: "One column. Its content is the cell, and it gets the row." do
    attr(:label, :string, required: true, doc: "The heading.")
    attr(:width, :string, doc: "A width for a CSS grid, such as `1.3fr` or `6rem`.")
  end

  slot(:empty, doc: "What to show when there are no rows with the status.")

  def filter_table(assigns) do
    rows = for row <- assigns.rows, do: {row, to_string(row.status)}
    counts = Enum.frequencies_by(rows, &elem(&1, 1))

    filters =
      for filter <- assigns.filter,
          do: Map.put(filter, :count, filter[:count] || Map.get(counts, filter.value, 0))

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "filter")
      |> assign(:value, assigns.value || "")
      |> assign(:rows, rows)
      |> assign(:chips, filters)
      |> assign(:all, filters |> Enum.map(& &1.count) |> Enum.sum() |> max(length(rows)))
      |> assign(:widths, Enum.map_join(assigns.col, " ", &"minmax(0, #{&1[:width] || "1fr"})"))

    ~H"""
    <div id={@id} class={Class.merge(["lui-agent-filter", @class])} {@rest}>
      <div
        class="lui-agent-filter-chips"
        role="group"
        aria-label={Shared.translate("Filter %{label}", label: @label)}
      >
        <button
          type="button"
          aria-pressed={to_string(@value == "")}
          phx-click={@on_change}
          phx-value-status=""
        >{Shared.translate("All")} <span>{@all}</span></button>
        <button
          :for={filter <- @chips}
          type="button"
          aria-pressed={to_string(@value == filter.value)}
          data-color={filter[:color]}
          phx-click={@on_change}
          phx-value-status={filter.value}
        ><i></i>{render_slot(filter)} <span>{filter.count}</span></button>
      </div>
      <div class="lui-agent-card" role="region" aria-label={@label} tabindex="0">
        <div role="table" aria-label={@label} style={"--cols: #{@widths}"}>
          <div role="rowgroup">
            <div role="row">
              <div role="presentation">
                <div :for={col <- @col} role="columnheader">{col.label}</div>
              </div>
            </div>
          </div>
          <div role="rowgroup">
            <div
              :for={{row, status} <- @rows}
              :key={row.id}
              id={"#{@id}-#{row.id}"}
              role="row"
              data-hidden={@value not in ["", status]}
            >
              <div role="presentation">
                <div :for={col <- @col} role="cell">
                  <span :if={col.inner_block}>{render_slot(col, row)}</span>
                  <.tag
                    :if={!col.inner_block}
                    filter={Enum.find(@filter, &(&1.value == status))}
                    status={status}
                  />
                </div>
              </div>
            </div>
          </div>
        </div>
        <%= if Enum.all?(@rows, fn {_row, status} -> @value not in ["", status] end) do %>
          {render_slot(@empty)}
          <EmptyState.empty_state
            :if={@empty == []}
            icon="inbox"
            title={Shared.translate("Nothing here yet")}
          />
        <% end %>
      </div>
    </div>
    """
  end

  attr(:filter, :map, required: true)
  attr(:status, :string, required: true)

  defp tag(assigns) do
    ~H"""
    <span class="lui-agent-tags">
      <span data-color={@filter[:color]}>{if @filter, do: render_slot(@filter), else: @status}</span>
    </span>
    """
  end
end
