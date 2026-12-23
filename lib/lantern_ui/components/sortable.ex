defmodule LanternUI.Components.Sortable do
  @moduledoc """
  `sortable/1` moves items within a list and between lists, by drag or by keyboard.
  Several in one group make a board. `drop_zone/1` is a visible place to drop them.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated

  @doc """
  One list. You render the items; give each `data-part="item"`, a `data-id`,
  `draggable="true"` and `tabindex="0"`.

      <.sortable id="next" key="next" group="board" on_drop="move" reorder>
        <ul>
          <li :for={id <- ~w(a b)} id={"item-" <> id} data-part="item" data-id={id}
              draggable="true" tabindex="0">
            {id}
          </li>
        </ul>
      </.sortable>

  The list reports what was moved and your LiveView changes the order. It pushes `on_drop`
  with `ids`, `from` and `to` (the `key` of each list) and `before_id`, the item they go in
  front of, or `nil` for the end:

      def handle_event("move", %{"ids" => ids, "to" => to, "before_id" => before}, socket)

  Items move between lists of the same `group`. Dragging an item marked `data-selected`
  takes every selected item. On a focused item, Alt with Up or Down moves it in a `reorder`
  list, and Alt with Left or Right sends it to the previous or next list. Safari on iOS 15
  and Chrome on Android drag by touch; Firefox for Android and Samsung Internet do not, so
  also offer a button or a menu.

  On a board, `accepts` says which lists a list takes from, and `optimistic` moves the card
  at once. To refuse an optimistic move, reply `{:reply, %{ok: false}, socket}` and the card
  goes back. Give each item a DOM `id`, and check every move on the server: `accepts` only
  guides the browser.

      <.sortable id="done" key="done" group="board" accepts={["doing"]} optimistic on_drop="move">
        <ul></ul>
      </.sortable>
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:key, :string, required: true, doc: "Names this list in `from` and `to`.")
  attr(:group, :string, default: "default", doc: "Lists with the same group exchange items.")
  attr(:on_drop, :string, default: nil, doc: "Event pushed on a move. `sortable:drop` if nil.")
  attr(:event, :string, default: nil, doc: "Deprecated: use `on_drop`.")

  attr(:reorder, :boolean,
    default: false,
    doc: "Drop between items. Without it a move adds to the end."
  )

  attr(:accepts, :list,
    default: nil,
    doc:
      "Keys (without spaces) of the lists this one takes items from. " <>
        "`nil` takes from the whole group, `[]` from none."
  )

  attr(:optimistic, :boolean,
    default: false,
    doc: "Move an item dropped here at once; a reply of `%{ok: false}` moves it back."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(phx-target),
    doc: "HTML attributes. `phx-target` sends the event to a LiveComponent."
  )

  slot(:inner_block, required: true, doc: "The items and any `drop_zone/1`.")

  def sortable(assigns) do
    if assigns.event, do: Deprecated.once(:sortable_event, "sortable event= is now on_drop=")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-sortable", @class])}
      phx-hook="LanternSortable"
      data-key={@key}
      data-group={@group || "default"}
      data-event={@on_drop || @event || "sortable:drop"}
      data-reorder={@reorder}
      data-accepts={@accepts && Enum.join(@accepts, " ")}
      data-optimistic={@optimistic}
      {@rest}
    >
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
