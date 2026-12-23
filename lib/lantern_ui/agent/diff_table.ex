defmodule LanternUI.Agent.DiffTable do
  @moduledoc """
  `diff_table/1` shows what an agent wants to change in a table: the rows it takes out in
  red, the rows it adds in green, and the decision below.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  Each row is a map or a struct with an `id`. Its `change` is `added`, `removed`, or `nil` for
  a row that stays:

      <.diff_table title="Proposed menu cleanup" rows={@rows}>
        <:col :let={row} label="Flavor">{row.name}</:col>
        <:col :let={row} label="Supplier" width="60%">{row.supplier}</:col>
        <:actions>
          <.button size="sm" variant="solid" class="lui-agent-btn" phx-click="apply">Apply</.button>
        </:actions>
      </.diff_table>

  A cell takes whatever you put in it, also a field, a select or a button. Only screen readers
  get the `label` of a field. Put fields in a form with `phx-change` and render the values it
  sends, so that what someone types stays when the server sends new rows.

  With `on_toggle` a click on a changed row takes that change out or back in. Keep the ids of
  the ones that are out in `excluded`:

      <.diff_table
        title="Proposed menu cleanup"
        description="Click a changed row to leave it out"
        rows={@rows}
        excluded={@excluded}
        on_toggle="toggle"
        applied={@applied}
      >
        <:col :let={row} label="Flavor">{row.name}</:col>
      </.diff_table>

  The event gets the `id`:

      def handle_event("toggle", %{"id" => id}, socket) do
        excluded = socket.assigns.excluded
        excluded = if id in excluded, do: excluded -- [id], else: [id | excluded]
        {:noreply, assign(socket, excluded: excluded)}
      end

  `applied` says below that it is done, and nothing can be toggled any more.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:title, :string, required: true, doc: "What the change is about. It names the table too.")
  attr(:description, :string, default: nil, doc: "A short note opposite the title.")
  attr(:rows, :list, required: true, doc: "Maps or structs with `id` and `change`.")
  attr(:excluded, :list, default: [], doc: "Ids of the changes that are left out.")

  attr(:on_toggle, :any,
    default: nil,
    doc: "Event or `JS` command for a click on a changed row. It gets the `id`."
  )

  attr(:applied, :boolean, default: false, doc: "The changes are made.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :col, required: true, doc: "One column. Its content is the cell, and it gets the row." do
    attr(:label, :string, required: true, doc: "The heading.")
    attr(:width, :string, doc: "CSS width, such as `34%`. The others share what is left.")
  end

  slot(:summary, doc: "Replaces the count of changes below the table.")
  slot(:actions, doc: "Buttons to decide with. They are gone once it is `applied`.")

  def diff_table(assigns) do
    excluded = MapSet.new(assigns.excluded || [], &to_string/1)
    rows = for row <- assigns.rows, do: row(row, excluded)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "diff")
      |> assign(:rows, rows)
      |> assign(:count, count(rows, assigns.applied))
      |> assign(:last, length(assigns.col) - 1)
      |> assign(:widths, Enum.map_join(assigns.col, " ", &(&1[:width] || "minmax(0, 1fr)")))

    ~H"""
    <div id={@id} class={Class.merge(["lui-agent-card lui-agent-diff", @class])} {@rest}>
      <div class="lui-agent-diff-bar">
        <span id={"#{@id}-title"}>{@title}</span><small :if={@description}>{@description}</small>
      </div>
      <div role="table" aria-labelledby={"#{@id}-title"} style={"--cols: #{@widths}"}>
        <div role="rowgroup">
          <div role="row">
            <div role="presentation">
              <div :for={col <- @col} role="columnheader">{col.label}</div>
            </div>
          </div>
        </div>
        <div role="rowgroup">
          <div
            :for={{row, id, change, included?} <- @rows}
            :key={id}
            id={"#{@id}-row-#{id}"}
            role="row"
            data-change={change}
            data-excluded={!included?}
          >
            <div role="presentation">
              <div :for={{col, i} <- Enum.with_index(@col)} role="cell">
                <span id={i == 0 && "#{@id}-row-#{id}-name"}><span
                  :if={i == 0 && change}
                  class="lui-sr-only"
                >{Shared.translate(if change == "added", do: "Added", else: "Removed")} </span>{render_slot(
                  col,
                  row
                )}</span>
                <label :if={i == @last && change && @on_toggle}>
                  <input
                    type="checkbox"
                    checked={included?}
                    disabled={@applied}
                    aria-labelledby={"#{@id}-row-#{id}-name"}
                    phx-click={@on_toggle}
                    phx-value-id={id}
                  /><.icon name="check" />
                </label>
              </div>
            </div>
          </div>
        </div>
      </div>
      <div :if={@count || @summary != [] || @actions != []} class="lui-agent-diff-foot">
        <span role="status">
          <span :if={@applied} class="lui-agent-diff-applied">
            <i><.icon name="check" /></i>{render_slot(@summary) || @count}
          </span>
        </span>
        <span :if={!@applied} class="lui-agent-diff-summary">
          {render_slot(@summary) || @count}
        </span>
        <span :if={!@applied && @actions != []} class="lui-agent-diff-actions">
          {render_slot(@actions)}
        </span>
      </div>
    </div>
    """
  end

  defp row(row, excluded) do
    id = to_string(row.id)
    {row, id, change(Map.get(row, :change), id), id not in excluded}
  end

  # Someone decides from what this shows, so a change it cannot show is an error.
  defp change(nil, _id), do: nil
  defp change(change, _id) when change in ["added", :added], do: "added"
  defp change(change, _id) when change in ["removed", :removed], do: "removed"

  defp change(other, id) do
    raise ArgumentError,
          "`change` of the row #{id} in a diff_table must be added, removed or nil, got: #{inspect(other)}"
  end

  defp count(rows, applied) do
    changes =
      for {_row, _id, change, included?} when change != nil <- rows, do: {change, included?}

    cond do
      changes == [] ->
        nil

      applied ->
        changes |> Enum.count(&elem(&1, 1)) |> plural("1 edit applied", "%{count} edits applied")

      true ->
        for {kind, one, many} <- [
              {"removed", "1 removal", "%{count} removals"},
              {"added", "1 addition", "%{count} additions"}
            ],
            List.keymember?(changes, kind, 0) do
          changes |> Enum.count(&(&1 == {kind, true})) |> plural(one, many)
        end
        |> Enum.join(" · ")
    end
  end

  defp plural(1, one, _many), do: Shared.translate(one)
  defp plural(count, _one, many), do: Shared.translate(many, count: count)
end
