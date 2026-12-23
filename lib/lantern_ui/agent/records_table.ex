defmodule LanternUI.Agent.RecordsTable do
  @moduledoc """
  `records_table/1` is a spreadsheet of records where a column can be something an agent
  works out: sorting, selection, a menu for each column, and a calculation below it.
  `tags/1`, `records_setting/1` and `records_action/1` go inside.
  """
  use Phoenix.Component

  import LanternUI.Components.Button
  import LanternUI.Components.Dropdown
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.EmptyState
  alias LanternUI.Components.Popover
  alias LanternUI.Shared

  @doc """
  Each row is a map or a struct with an `id` and a `name`:

      <.records_table id="companies" label="Companies" rows={@companies}>
        <:col :let={company} label="Company">{company.name}</:col>
        <:col :let={company} label="Categories" icon="funnel"><.tags tags={company.tags} /></:col>
      </.records_table>

  The first column stays in view. Give the others a `key` to sort by them, to put a menu behind
  their heading, or a calculation below them. The server sorts and calculates:

      <.records_table
        id="companies"
        label="Companies"
        rows={@companies}
        sort_by={@sort_by}
        sort_dir={@sort_dir}
        on_sort="sort"
        selected={@selected}
        on_select="select"
      >
        <:col :let={company} label="Company" key="name">{company.name}</:col>
        <:col :let={company} label="Rivals" key="rivals" sortable pending={&(&1.id in @pending)}>
          {company.rivals}
        </:col>
        <:menu key="rivals">
          <.records_setting label="Model">{@model}</.records_setting>
          <.records_action icon="trash" phx-click="hide">Hide</.records_action>
        </:menu>
        <:foot key="name">{length(@companies)} companies</:foot>
      </.records_table>

  `on_sort` gets `%{"by" => key, "dir" => "asc"}`. `on_select` gets the `id` of a row, or
  `%{"all" => "true"}` and `"false"` from the box in the heading:

      def handle_event("select", %{"all" => all}, socket) do
        ids = if all == "true", do: Enum.map(socket.assigns.companies, & &1.id), else: []
        {:noreply, assign(socket, selected: ids)}
      end

  A cell that is `pending` says so until its value is there.

  The menu of a column has the id `companies-rivals-menu`. Close it from a button inside with
  `JS.dispatch("lantern:popover:set-open", to: "#companies-rivals-menu", detail: %{open: false})`.

  It is as high as its rows, up to 27rem. `fill` makes it as high as the box around it.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:label, :string, required: true, doc: "What the rows are, for screen readers.")
  attr(:rows, :list, required: true, doc: "Maps or structs with `id` and `name`, in order.")
  attr(:sort_by, :string, default: nil, doc: "The `key` of the column the rows are sorted by.")

  attr(:sort_dir, :string,
    default: "asc",
    values: ~w(asc desc),
    doc: "`desc` turns the arrow around."
  )

  attr(:on_sort, :any, default: nil, doc: "Event or `JS` command. It gets `by` and `dir`.")
  attr(:selected, :list, default: [], doc: "Ids of the selected rows.")

  attr(:on_select, :any,
    default: nil,
    doc: "Event or `JS` command for the checkboxes. It gets `id` or `all`. None without it."
  )

  attr(:fill, :boolean, default: false, doc: "Fill the box around it, without a border.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :col, required: true, doc: "One column. Its content is the cell, and it gets the row." do
    attr(:label, :string, required: true, doc: "The heading.")

    attr(:key, :string,
      doc: "Its name for `sort_by`, `:menu` and `:foot`. The `label` without it."
    )

    attr(:icon, :string, doc: "Icon before the heading.")
    attr(:width, :integer, doc: "Pixels to start with. 200 without it, and 270 for the first.")
    attr(:sortable, :boolean, doc: "Show the arrow that sorts.")
    attr(:pending, :any, doc: "Function that says for a row whether its value is still to come.")
  end

  slot :menu, doc: "What opens from the heading of the column with this `key`." do
    attr(:key, :string, required: true)
  end

  slot :foot, doc: "A calculation below the column with this `key`." do
    attr(:key, :string, required: true)
  end

  slot :new_col, doc: "One kind of column that can be added, in the menu behind the plus." do
    attr(:icon, :string, doc: "Icon before the name.")
    attr(:on_click, :any, required: true, doc: "Event or `JS` command.")
  end

  slot(:empty, doc: "What to show when there are no rows.")

  def records_table(assigns) do
    selected = MapSet.new(assigns.selected || [], &to_string/1)
    ids = MapSet.new(assigns.rows, &to_string(&1.id))
    picked = selected |> MapSet.intersection(ids) |> MapSet.size()

    cols =
      for {col, i} <- Enum.with_index(assigns.col),
          do:
            Map.merge(col, %{
              key: col[:key] || col.label,
              width: col[:width] || if(i == 0, do: 270, else: 200),
              index: i
            })

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "records")
      |> assign(:chosen, selected)
      |> assign(:all?, picked > 0 and picked == length(assigns.rows))
      |> assign(:some?, picked > 0 and picked < length(assigns.rows))
      |> assign(:cols, cols)
      |> assign(:width, Enum.sum(Enum.map(cols, & &1.width)) + 100)
      |> assign(
        :busy,
        for(col <- cols, Enum.any?(assigns.rows, &pending?(col, &1)), do: col.label)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-records", @class])}
      data-fill={@fill}
      phx-hook="LanternAgentRecords"
      {@rest}
    >
      <span class="lui-sr-only" role="status">
        {if @busy != [],
          do: Shared.translate("Calculating %{columns}", columns: Enum.join(@busy, ", "))}
      </span>
      <div role="region" aria-label={@label} tabindex="0">
        <table style={"min-width: #{@width}px"} data-width={@width}>
          <colgroup>
            <col
              :for={col <- @cols}
              data-key={col.key}
              data-width={col.width}
              style={"width: #{col.width}px"}
            />
            <col data-width="100" style="width: 100px" />
          </colgroup>
          <thead>
            <tr>
              <.column
                :for={col <- @cols}
                id={@id}
                col={col}
                menu={Enum.find(@menu, &(&1.key == col.key))}
                dir={col.key == @sort_by && (@sort_dir || "asc")}
                on_sort={@on_sort}
              >
                <label :if={col.index == 0 && @on_select}>
                  <input
                    type="checkbox"
                    aria-label={Shared.translate("Select all %{label}", label: @label)}
                    checked={@all?}
                    data-some={@some?}
                    phx-click={@on_select}
                    phx-value-all={to_string(!@all?)}
                  />
                </label>
              </.column>
              <th><.tools id={@id} new_col={@new_col} on_select={@on_select} /></th>
            </tr>
          </thead>
          <tbody>
            <tr
              :for={row <- @rows}
              :key={row.id}
              id={"#{@id}-row-#{row.id}"}
              phx-no-format
            ><.name row={row} col={@col} chosen={to_string(row.id) in @chosen} on_select={@on_select}
            /><td :for={col <- tl(@col)}><.value row={row} col={col} /></td><td></td></tr>
          </tbody>
          <tfoot :if={@foot != [] && @rows != []}>
            <tr>
              <td :for={col <- @cols}>{render_slot(Enum.filter(@foot, &(&1.key == col.key)))}</td>
              <td></td>
            </tr>
          </tfoot>
        </table>
        <%= if @rows == [] do %>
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

  # The rows take `@col` as it came, and no spaces between tags: LiveView sends less.
  attr(:row, :map, required: true)
  attr(:col, :list, required: true)
  attr(:chosen, :boolean, required: true)
  attr(:on_select, :any, required: true)

  defp name(assigns) do
    ~H"""
    <th scope="row" phx-no-format><div><label :if={@on_select}><input
      type="checkbox"
      aria-label={Shared.translate("Select %{name}", name: @row.name)}
      checked={@chosen}
      phx-click={@on_select}
      phx-value-id={@row.id}
    /></label><i aria-hidden="true">{String.first(@row.name)}</i><span>{render_slot(hd(@col), @row)}</span></div></th>
    """
  end

  attr(:row, :map, required: true)
  attr(:col, :map, required: true)

  defp value(assigns) do
    if pending?(assigns.col, assigns.row),
      do: ~H|<span class="lui-agent-records-pending">{Shared.translate("Calculating…")}</span>|,
      else: ~H"{render_slot(@col, @row)}"
  end

  attr(:id, :string, required: true)
  attr(:col, :map, required: true)
  attr(:menu, :map, required: true)
  attr(:dir, :any, required: true, doc: "`asc` or `desc` when the rows are sorted by it.")
  attr(:on_sort, :any, required: true)
  slot(:inner_block)

  defp column(assigns) do
    ~H"""
    <th
      scope="col"
      aria-sort={@col[:sortable] && @dir && if(@dir == "desc", do: "descending", else: "ascending")}
    >
      <div>
        {render_slot(@inner_block)}
        <.heading id={@id} col={@col} menu={@menu} />
        <button
          :if={@col[:sortable]}
          type="button"
          class="lui-agent-records-sort"
          aria-label={Shared.translate("Sort by %{column}", column: @col.label)}
          phx-click={@on_sort}
          phx-value-by={@col.key}
          phx-value-dir={if @dir == "asc", do: "desc", else: "asc"}
        >
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12l7 7 7-7" /></svg>
        </button>
      </div>
      <span
        class="lui-agent-records-resize"
        role="separator"
        tabindex="0"
        aria-orientation="vertical"
        aria-label={Shared.translate("Width of %{column}", column: @col.label)}
        aria-valuenow={@col.width}
        aria-valuemin={if @col.index == 0, do: 180, else: 120}
        aria-valuemax="800"
      ></span>
    </th>
    """
  end

  attr(:id, :string, required: true)
  attr(:col, :map, required: true)
  attr(:menu, :map, required: true)

  defp heading(%{menu: nil} = assigns) do
    ~H"""
    <span class="lui-agent-records-head"><.icon :if={@col[:icon]} name={@col[:icon]} /><span>{@col.label}</span></span>
    """
  end

  defp heading(assigns) do
    ~H"""
    <Popover.popover
      id={"#{@id}-#{@col.key}-menu"}
      class="lui-agent-records-menu lui-agent-records-config"
    >
      <button type="button" class="lui-agent-records-head">
        <.icon :if={@col[:icon]} name={@col[:icon]} /><span>{@col.label}</span>
      </button>
      <:content>
        <Parts.glide id={"#{@id}-#{@col.key}-menu-items"}>
          <strong>{@col.label}</strong>
          {render_slot(@menu)}
        </Parts.glide>
      </:content>
    </Popover.popover>
    """
  end

  attr(:id, :string, required: true)
  attr(:new_col, :list, required: true)
  attr(:on_select, :any, required: true)

  defp tools(assigns) do
    ~H"""
    <div class="lui-agent-records-tools">
      <.dropdown
        :if={@new_col != []}
        id={"#{@id}-new"}
        placement="bottom-end"
        class="lui-agent-records-menu"
      >
        <:toggle>
          <.button
            type="button"
            size="icon-sm"
            variant="ghost"
            aria-label={Shared.translate("New column")}
          ><.icon name="plus" /></.button>
        </:toggle>
        <Parts.glide id={"#{@id}-new-items"}>
          <.dropdown_header>{Shared.translate("New column")}</.dropdown_header>
          <.dropdown_button
            :for={kind <- @new_col}
            phx-click={kind.on_click}
            data-glide-row
            data-new
          >
            <.icon :if={kind[:icon]} name={kind[:icon]} />{render_slot(kind)}
          </.dropdown_button>
        </Parts.glide>
      </.dropdown>
      <.dropdown id={"#{@id}-options"} placement="bottom-end" class="lui-agent-records-menu">
        <:toggle>
          <.button
            type="button"
            size="icon-sm"
            variant="ghost"
            aria-label={Shared.translate("Table options")}
          ><.icon name="ellipsis-horizontal" /></.button>
        </:toggle>
        <Parts.glide id={"#{@id}-options-items"}>
          <.dropdown_button data-glide-row data-widths="0.8">
            <.icon name="arrows-pointing-in" />{Shared.translate("Compact columns")}
          </.dropdown_button>
          <.dropdown_button data-glide-row data-widths="1">
            <.icon name="arrow-path" />{Shared.translate("Reset column widths")}
          </.dropdown_button>
          <.dropdown_button
            :if={@on_select}
            data-glide-row
            phx-click={@on_select}
            phx-value-all="false"
          >
            <.icon name="x-mark" />{Shared.translate("Clear selection")}
          </.dropdown_button>
        </Parts.glide>
      </.dropdown>
    </div>
    """
  end

  defp pending?(%{pending: pending}, row) when is_function(pending, 1), do: pending.(row)
  defp pending?(_col, _row), do: false

  @doc """
  Tags in one line. In a `records_table/1` those that do not fit become `+2`, and the names
  show when the pointer rests on them.

      <.tags tags={["Local", {"Wholesale", "warning"}, {"Gelato", 3}]} />
  """
  attr(:tags, :list,
    required: true,
    doc:
      "Names, or `{name, color}`. The color is one of Lantern's, `cyan`, or 1 to 6 from its charts for tags that are just different."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def tags(assigns) do
    assigns = assign(assigns, :tags, Enum.map(assigns.tags || [], &tag/1))

    ~H"""
    <span class={Class.merge(["lui-agent-tags", @class])} title={title(@tags)} {@rest}><span
      :for={{name, color} <- @tags}
      data-color={color}
    >{name}</span></span>
    """
  end

  defp tag({name, color}), do: {name, color}
  defp tag(name), do: {name, nil}

  defp title([_, _ | _] = tags), do: Enum.map_join(tags, ", ", &elem(&1, 0))
  defp title(_one), do: nil

  @doc """
  One line in the menu of a column: a name, and what it is set to.

      <.records_setting label="Model">Fable 5.2</.records_setting>
  """
  attr(:label, :string, required: true, doc: "The name.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The value: text, a switch, a dropdown.")

  def records_setting(assigns) do
    ~H"""
    <div class={Class.merge(["lui-agent-records-setting", @class])} {@rest}>
      <span>{@label}</span> {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  One thing to do in the menu of a column.

      <.records_action icon="trash" phx-click="hide">Hide from view</.records_action>
  """
  attr(:icon, :string, default: nil, doc: "Icon before the text.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The text.")

  def records_action(assigns) do
    ~H"""
    <button
      type="button"
      class={Class.merge(["lui-agent-records-action", @class])}
      data-glide-row
      {@rest}
    >
      <.icon :if={@icon} name={@icon} />{render_slot(@inner_block)}
    </button>
    """
  end
end
