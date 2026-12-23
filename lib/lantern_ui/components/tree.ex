defmodule LanternUI.Components.Tree do
  @moduledoc """
  Accessible tree — a WAI-ARIA APG treeview for nested navigation (environments,
  source choosers, file trees), with a checkbox per row when people choose from it.
  No drag-and-drop.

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
  Without `on_select` a click on a parent opens and closes it.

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

  attr(:on_check, :string,
    default: nil,
    doc: "Server event pushed by a checkbox or Space (`%{id, checked}`)."
  )

  attr(:remember, :string,
    default: nil,
    doc:
      "Name under which the browser remembers what is open. On the next visit it sends " <>
        "`on_toggle` for each item that was left another way."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the tree root.")
  attr(:rest, :global, doc: "HTML attributes. `phx-target` sends the events to a LiveComponent.")

  slot(:inner_block,
    doc: "One or more `tree_item/1` children. Receives the tree state: `<.tree :let={t}>`."
  )

  slot(:empty,
    doc: "Shown instead of the tree while it has no items."
  )

  @doc """
  Renders the tree. `:empty` says what will be here while there are no items.

      <.tree :let={t} id="files" label="Files" current_id="readme" expanded_ids={["lib"]}>
        <.tree_item tree={t} id="lib" label="lib">
          <.tree_item tree={t} id="app" label="app.ex" />
        </.tree_item>
        <.tree_item tree={t} id="readme" label="README.md" />
        <:empty>No files yet.</:empty>
      </.tree>

  In a tree of thousands, give a closed folder no children, and say that it has them:

      <.tree :let={t} id="disk" label="Disk" expanded_ids={@open} on_toggle="toggle">
        <.tree_item :for={folder <- @folders} tree={t} id={folder.id} label={folder.name} parent>
          <.tree_item :for={file <- folder.id in @open && folder.files || []} tree={t} id={file.id} label={file.name} />
        </.tree_item>
      </.tree>
  """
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
      data-on-check={@on_check}
      data-remember={@remember}
      {@rest}
    >
      {render_slot(@inner_block, @state)}
    </ul>
    <%!-- Only the page knows if the caller's loop gave items: CSS shows the one or the other. --%>
    <div :if={@empty != []} class={Class.merge(["lui-tree-empty", @class])}>
      {render_slot(@empty)}
    </div>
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

  attr(:checked, :any,
    default: nil,
    doc:
      "`true`, `false`, or `:mixed` for a parent of both, gives it a checkbox. The server " <>
        "works out the parents."
  )

  attr(:parent, :boolean,
    default: nil,
    doc: "Whether it can open. Left out, it can when it has children."
  )

  attr(:mono, :boolean,
    default: false,
    doc: "The label in the code font, for the name of a file."
  )

  attr(:navigate, :string, default: nil, doc: "Go to another LiveView, instead of `on_select`.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")

  attr(:state, :string,
    default: nil,
    values: [nil, "error"],
    doc: "Optional visual state. `error` tints the row; keep a text label in `:trailing` too."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the treeitem.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:icon, doc: "Leading glyph before the label.")
  slot(:input, doc: "A field in place of the label, while people rename it.")

  slot :trailing,
    doc: "Status, count, error text or a button at the end. Several stand in columns." do
    attr(:width, :string, doc: "Width of the column, such as `3rem`. Its content is at the end.")
  end

  slot(:inner_block, doc: "Child `tree_item/1` nodes. Presence makes this a parent.")

  @doc """
  Renders one node. Nested `tree_item/1` children make it a folder.

      <.tree :let={t} id="services" label="Services">
        <.tree_item tree={t} id="api" label="api" state="error">
          <:icon><.icon name="folder" /></:icon>
          <:trailing>Failed</:trailing>
        </.tree_item>
      </.tree>

  With `checked` it has a checkbox. A press on it, or Space, sends `on_check` and not `on_select`:

      <.tree :let={t} id="sources" label="Sources" expanded_ids={["docs"]} on_check="include">
        <.tree_item tree={t} id="docs" label="docs" checked={:mixed}>
          <.tree_item tree={t} id="intro.md" label="intro.md" mono checked>
            <:trailing width="4rem">2 KB</:trailing>
          </.tree_item>
          <.tree_item tree={t} id="draft.md" label="draft.md" mono checked={false} />
        </.tree_item>
      </.tree>

  It can be a link, and a button in `:trailing` is a button of its own:

      <.tree :let={t} id="chats" label="Chats" current_id="c1">
        <.tree_item tree={t} id="c1" label="Weekly plan" patch="/chats/1">
          <:trailing><.button size="icon-xs" variant="ghost" label="Delete" reveal>×</.button></:trailing>
        </.tree_item>
      </.tree>
  """
  def tree_item(assigns) do
    %{id: id, tree: tree, __changed__: changed} = assigns

    has_children =
      if is_nil(assigns.parent), do: children?(assigns.inner_block), else: assigns.parent

    assigns = assign(assigns, :to, Map.take(assigns, [:navigate, :patch, :href]))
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
      aria-checked={!is_nil(@checked) && to_string(@checked)}
      aria-disabled={@disabled && "true"}
      tabindex={if @current && !@disabled, do: "0", else: "-1"}
      {@rest}
    >
      <span class="lui-tree-row" data-part="row">
        <span :if={@has_children} class="lui-tree-expander" data-part="expander" aria-hidden="true">
          <Icon.icon name="chevron-right" class="lui-tree-expander-icon" />
        </span>
        <span :if={!@has_children} class="lui-tree-expander-spacer" aria-hidden="true"></span>
        <span :if={!is_nil(@checked)} class="lui-tree-check" data-part="check" aria-hidden="true"></span>
        <span :if={@icon != []} class="lui-tree-icon">{render_slot(@icon)}</span>
        <span :if={@input != []} class="lui-tree-label">{render_slot(@input)}</span>
        <.link
          :if={@input == [] && Enum.any?(Map.values(@to))}
          class="lui-tree-label"
          data-part="label"
          data-mono={@mono}
          tabindex="-1"
          {@to}
        >{@label}</.link>
        <span
          :if={@input == [] && !Enum.any?(Map.values(@to))}
          class="lui-tree-label"
          data-part="label"
          data-mono={@mono}
        >{@label}</span>
        <span
          :for={trailing <- @trailing}
          class="lui-tree-trailing"
          style={trailing[:width] && "width: #{trailing.width}"}
        >{render_slot(trailing)}</span>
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
