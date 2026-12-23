defmodule LanternUI.Components.Sortable do
  @moduledoc """
  `sortable/1` moves items within a list and between lists, by drag or by keyboard.
  Several in one group make a board. `drop_zone/1` is a visible place to drop them.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated

  # What screen readers hear. `list` is the `aria-label` of the list, or else its `key`.
  defp word(:help), do: "Alt with an arrow key moves an item."
  defp word(:moved), do: "%{item} moved to %{list}, %{at} of %{of}"
  defp word(:same), do: "%{item} stays in %{list}, %{at} of %{of}"
  defp word(:gone), do: "%{item} moved to %{list}"

  @doc """
  One list. You render the items; give each a DOM `id`, `data-part="item"`, a `data-id`,
  `draggable="true"` and `tabindex="0"`. Name the list with `aria-label`.

      <.sortable id="next" key="next" group="board" aria-label="Next" on_drop="move" reorder>
        <ul>
          <li :for={id <- ~w(a b)} id={"item-" <> id} data-part="item" data-id={id}
              draggable="true" tabindex="0">
            {id}
          </li>
        </ul>
      </.sortable>

  A move pushes `on_drop` with `ids`, `from` and `to` (the `key` of each list) and `before_id`,
  the item they go in front of, or `nil` for the end:

      def handle_event("move", %{"ids" => ids, "to" => to, "before_id" => before}, socket)

  The item moves on the screen at once. After your answer it is where you rendered it, so
  change your assigns in this event, and to refuse a move, change nothing. Check every move:
  the ids, `from` and `to` come from the browser.

  Items move between lists of the same `group`. `accepts` says which lists a list takes from,
  and the others are dimmed during a drag:

      <.sortable id="done" key="done" group="board" aria-label="Done" accepts={["doing"]}
        on_drop="move">
        <ul></ul>
      </.sortable>

  Dragging an item marked `data-selected` takes every selected item. By touch, hold an item for
  a moment first. On a focused item, Alt with Up or Down moves it in a `reorder` list, and Alt
  with Left or Right sends it to the previous or next list. Screen readers hear where it went.
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:key, :string, required: true, doc: "Names this list in `from` and `to`.")
  attr(:group, :string, default: "default", doc: "Lists with the same group exchange items.")
  attr(:on_drop, :string, default: nil, doc: "Event pushed on a move. `sortable:drop` if nil.")
  attr(:event, :string, default: nil, doc: "Deprecated: use `on_drop`.")

  attr(:reorder, :boolean,
    default: false,
    doc: "Drop between items. Without it a move adds to the end, and the list's own items stay."
  )

  attr(:accepts, :list,
    default: nil,
    doc:
      "Keys (without spaces) of the lists this one takes items from. " <>
        "`nil` takes from the whole group, `[]` from none."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(phx-target),
    doc:
      "HTML attributes, `aria-label` first of all. `phx-target` sends the event to a LiveComponent."
  )

  slot(:inner_block, required: true, doc: "The items and any `drop_zone/1`.")

  def sortable(assigns) do
    if assigns.event, do: Deprecated.once(:sortable_event, "sortable event= is now on_drop=")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-sortable", @class])}
      role="group"
      aria-describedby={"#{@id}-help"}
      phx-hook="LanternSortable"
      data-key={@key}
      data-group={@group || "default"}
      data-event={@on_drop || @event || "sortable:drop"}
      data-reorder={@reorder}
      data-accepts={@accepts && Enum.join(@accepts, " ")}
      {@rest}
    >
      <span id={"#{@id}-help"} hidden>{word(:help)}</span>
      <span
        class="lui-sr-only"
        role="status"
        data-part="status"
        data-moved={word(:moved)}
        data-same={word(:same)}
        data-gone={word(:gone)}
      ></span>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A visible place to drop in a `sortable/1`, for an empty list or a list that only collects.
  A drop on it adds to the end.

      <.sortable id="archive" key="archive" group="mail" on_drop="archive">
        <.drop_zone variant="target">
          Drop here to archive
          <:action><.button size="xs" phx-click="archive-all">All</.button></:action>
        </.drop_zone>
      </.sortable>
  """
  attr(:variant, :string,
    default: "default",
    values: ~w(default target),
    doc: "`target` marks the one list that also receives new things, such as scans."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "What happens on a drop.")
  slot(:action, doc: "A control at the end.")

  def drop_zone(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-drop-zone", @class])}
      data-part="drop-zone"
      data-variant={@variant || "default"}
      {@rest}
    >
      <Icon.icon
        name={if @variant == "target", do: "map-pin", else: "plus"}
        class="lui-drop-zone-icon"
      />
      <span class="lui-drop-zone-label">{render_slot(@inner_block)}</span>
      <span :if={@action != []} class="lui-drop-zone-action">{render_slot(@action)}</span>
    </div>
    """
  end
end
