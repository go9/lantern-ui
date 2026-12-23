defmodule LanternUI.Components.Tree do
  @moduledoc """
  Accessible tree — a WAI-ARIA APG treeview for nested navigation (environments,
  source choosers, file trees). No drag-and-drop, no multi-select.

      <.tree :let={t} id="envs" label="Environments" current_id={@current_id}
        expanded_ids={@expanded_ids} on_select="tree_select" on_toggle="tree_toggle">
        <.tree_item tree={t} id="prod" label="Production">
          <.tree_item tree={t} id="prod-api" label="api" />
          <.tree_item tree={t} id="prod-web" label="web" />
        </.tree_item>
        <.tree_item tree={t} id="staging" label="Staging" />
      </.tree>

  Every item, at any depth, takes the state that `tree/1` hands out with `:let`.

  The server owns `current_id` and `expanded_ids` (and therefore `aria-current`,
  `aria-expanded`, and which groups are `hidden`). `current_id` is the node the
  app is showing — it stays put while the keyboard moves. The `LanternTree` hook
  owns roving tabindex (the first enabled item when nothing is current),
  `aria-selected` (single-select follows focus), typeahead, and the APG keys (Arrows, Home, End, Enter/Space). Expand/collapse and
  activation are pushed to the server so focus can survive a LiveView patch.

  Expand the ancestors of `current_id` yourself; a current node inside a
  collapsed group is not keyboard-reachable until those parents are expanded.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias Phoenix.LiveView.JS

  attr(:id, :string, required: true, doc: "Stable tree id. Required; the hook root.")

  attr(:label, :string,
    required: true,
    doc: "Accessible name for the tree (`aria-label`)."
  )

  attr(:current_id, :string,
    default: nil,
    doc: "Id of the node the app is showing (`aria-current`). Distinct from keyboard focus."
  )

  attr(:expanded_ids, :list,
    default: [],
    doc: "Ids of expanded parent nodes. Collapsed groups stay in the DOM with `hidden`."
  )

  attr(:on_select, :string,
    default: nil,
    doc: "Server event pushed on activate (`%{id}`). Enter, Space, or a row click."
  )

  attr(:on_toggle, :string,
    default: nil,
    doc: "Server event pushed on expand/collapse (`%{id, expanded}`)."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the tree root.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot(:inner_block,
    doc: "One or more `tree_item/1` children. Receives the tree state: `<.tree :let={t}>`."
  )

  slot(:empty,
    doc:
      "Shown instead of the tree, since a tree must have items. " <>
        "Pass it only when there are none: `<:empty :if={@files == []}>`."
  )

  @doc """
  Renders the tree. Without an `:empty` slot, give it at least one item.

      <.tree :let={t} id="files" label="Files" current_id="readme" expanded_ids={["lib"]}>
        <.tree_item tree={t} id="lib" label="lib">
          <.tree_item tree={t} id="app" label="app.ex" />
        </.tree_item>
        <.tree_item tree={t} id="readme" label="README.md" />
      </.tree>
  """
  def tree(%{empty: [_ | _]} = assigns) do
    ~H"""
    <div id={@id} class={Class.merge(["lui-tree lui-tree-empty", @class])} {@rest}>
      {render_slot(@empty)}
    </div>
    """
  end

  def tree(assigns) do
    assigns =
      assign(assigns, :state, %{
        current_id: assigns.current_id && to_string(assigns.current_id),
        expanded_ids: MapSet.new(assigns.expanded_ids || [], &to_string/1),
        changed:
          for(key <- [:inner_block, :current_id, :expanded_ids], changed?(assigns, key), do: key)
      })

    ~H"""
    <ul
      id={@id}
      class={Class.merge(["lui-tree", @class])}
      role="tree"
      aria-label={@label}
      tabindex={!@state.current_id && "0"}
      phx-hook="LanternTree"
      phx-mounted={
        JS.ignore_attributes(["tabindex", "aria-selected"], to: {:inner, "[data-part=\"item\"]"})
      }
      data-on-select={@on_select}
      data-on-toggle={@on_toggle}
      {@rest}
    >
      {render_slot(@inner_block, @state)}
    </ul>
    """
  end

  attr(:tree, :map, required: true, doc: "The state from `<.tree :let={t}>`: `tree={t}`.")

  attr(:id, :string,
    required: true,
    doc: "Stable node id. Unique within the page; used as the DOM id."
  )

  attr(:label, :string, required: true, doc: "Accessible name; also the typeahead target.")

  attr(:disabled, :boolean,
    default: false,
    doc: "Skip this node in keyboard navigation and activation."
  )

  attr(:state, :string,
    default: nil,
    values: [nil, "error"],
    doc: "Optional visual state. `error` tints the row; keep a text label in `:trailing` too."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the treeitem.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:icon, doc: "Leading glyph before the label.")
  slot(:trailing, doc: "Trailing status, count, or error text.")
  slot(:inner_block, doc: "Child `tree_item/1` nodes. Presence makes this a parent.")

  @doc """
  Renders one node. Nested `tree_item/1` children make it a folder.

      <.tree :let={t} id="services" label="Services">
        <.tree_item tree={t} id="api" label="api" state="error">
          <:icon><.icon name="folder" /></:icon>
          <:trailing>Failed</:trailing>
        </.tree_item>
      </.tree>
  """
  def tree_item(assigns) do
    %{id: id, tree: tree, __changed__: changed} = assigns
    has_children = children?(assigns.inner_block)
    expanded = has_children and to_string(id) in tree.expanded_ids
    current = tree.current_id == to_string(id)

    # `tree` comes from `:let`, so LiveView marks the whole item as changed. When
    # only the tree's state changed, send just what depends on it.
    if match?(%{tree: _}, changed) and :inner_block not in tree.changed do
      %{assigns | __changed__: Map.take(changed, [:inner_block])}
      |> Map.merge(%{has_children: has_children, expanded: expanded, current: current})
      |> mark(:expanded, has_children and :expanded_ids in tree.changed)
      |> mark(:current, :current_id in tree.changed)
    else
      assign(assigns, has_children: has_children, expanded: expanded, current: current)
    end
    |> render_item()
  end

  defp mark(assigns, key, true), do: put_in(assigns.__changed__[key], true)
  defp mark(assigns, _key, false), do: assigns

  defp render_item(assigns) do
    ~H"""
    <li
      id={@id}
      class={Class.merge(["lui-tree-item", @class])}
      role="treeitem"
      data-part="item"
      data-id={@id}
      data-label={@label}
      data-state={@state}
      aria-expanded={if @has_children, do: to_string(@expanded)}
      aria-selected={to_string(@current)}
      aria-current={@current && "true"}
      aria-disabled={@disabled && "true"}
      tabindex={if @current && !@disabled, do: "0", else: "-1"}
      {@rest}
    >
      <span class="lui-tree-row" data-part="row">
        <span :if={@has_children} class="lui-tree-expander" data-part="expander" aria-hidden="true">
          <Icon.icon name="chevron-right" class="lui-tree-expander-icon" />
        </span>
        <span :if={!@has_children} class="lui-tree-expander-spacer" aria-hidden="true"></span>
        <span :if={@icon != []} class="lui-tree-icon">{render_slot(@icon)}</span>
        <span class="lui-tree-label" data-part="label">{@label}</span>
        <span :if={@trailing != []} class="lui-tree-trailing">{render_slot(@trailing)}</span>
      </span>
      <ul
        :if={@has_children}
        role="group"
        class="lui-tree-group"
        data-part="group"
        hidden={!@expanded}
      >
        {render_slot(@inner_block)}
      </ul>
    </li>
    """
  end

  # Named slots (:icon, :trailing) still produce a default inner_block whose
  # HEEx static is empty / whitespace. Real children add dynamics, so static
  # has more than one part (length = dynamics + 1).
  defp children?([]), do: false

  defp children?(slots) when is_list(slots) do
    Enum.any?(slots, &slot_children?/1)
  end

  defp slot_children?(%{inner_block: %Phoenix.LiveView.Rendered{static: static}}) do
    parts = List.wrap(static)

    Enum.any?(parts, fn
      bin when is_binary(bin) -> String.trim(bin) != ""
      _ -> true
    end) or length(parts) > 1
  end

  defp slot_children?(%{inner_block: fun}) when is_function(fun), do: true
  defp slot_children?(_), do: true
end
