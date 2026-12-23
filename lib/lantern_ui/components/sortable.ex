defmodule LanternUI.Components.Sortable do
  @moduledoc """
  `sortable/1` moves items within a list and between lists, by drag or by keyboard.
  Several in one group make a board. `drop_zone/1` is a visible place to drop them.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared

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
      <span id={"#{@id}-help"} hidden>{Shared.translate("Alt with an arrow key moves an item.")}</span>
      <span
        class="lui-sr-only"
        role="status"
        data-part="status"
        data-moved={Shared.translate("%{item} moved to %{list}, %{at} of %{of}")}
        data-same={Shared.translate("%{item} stays in %{list}, %{at} of %{of}")}
        data-gone={Shared.translate("%{item} moved to %{list}")}
      ></span>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  An item of a `sortable/1`, drawn as a card: a grip, its place, what it is, and controls.

      <.sortable id="steps" key="steps" aria-label="Steps" on_drop="move" reorder>
        <.sortable_item :for={{step, n} <- Enum.with_index(@steps, 1)} id={"step-\#{step.id}"}
          value={step.id} position={n} label={step.name}>
          <strong>{step.name}</strong>
          <p>{step.text}</p>
          <:actions><.switch name="on" checked={step.on} aria-label={step.name} /></:actions>
          <:footer>
            <.badge size="sm">Draft</.badge>
            <.move_buttons label={step.name} />
          </:footer>
        </.sortable_item>
      </.sortable>
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:value, :any, required: true, doc: "What `ids` and `before_id` say for this item.")
  attr(:label, :string, required: true, doc: "What it is, for screen readers.")
  attr(:position, :integer, default: nil, doc: "Its place, as a number in front of it.")
  attr(:locked, :boolean, default: false, doc: "It stays where it is, and shows a lock.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "What it is, in a line or two.")
  slot(:actions, doc: "A control at the end of the first line, such as a `switch`.")
  slot(:footer, doc: "A second line with small controls. `move_buttons` go to its end.")

  def sortable_item(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-sortable-item", @class])}
      role="group"
      aria-label={@label}
      data-part={!@locked && "item"}
      data-id={!@locked && @value}
      draggable={!@locked && "true"}
      tabindex={!@locked && "0"}
      {@rest}
    >
      <div class="lui-sortable-item-line">
        <Icon.icon :if={@locked} name="lock-closed" />
        <span :if={!@locked} class="lui-sortable-grip" aria-hidden="true"></span>
        <span :if={@position} class="lui-sortable-place">{@position}</span>
        <div class="lui-sortable-item-body">{render_slot(@inner_block)}</div>
        {render_slot(@actions)}
      </div>
      <div :if={@footer != []} class="lui-sortable-item-foot">{render_slot(@footer)}</div>
    </div>
    """
  end

  @doc """
  Up and down buttons for the item around them, for people who cannot drag or do not know the
  keys. They send `on_drop` of the list, as a drag does.

      <.move_buttons label={@step.name} />
  """
  attr(:label, :string, required: true, doc: "What moves, for the names of the buttons.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def move_buttons(assigns) do
    ~H"""
    <span class={Class.merge(["lui-move-buttons", @class])} {@rest}>
      <Button.button
        type="button"
        size="icon-sm"
        variant="ghost"
        data-step="-1"
        label={Shared.translate("Move %{item} up", item: @label)}
      >
        <Icon.icon name="arrow-up" />
      </Button.button>
      <Button.button
        type="button"
        size="icon-sm"
        variant="ghost"
        data-step="1"
        label={Shared.translate("Move %{item} down", item: @label)}
      >
        <Icon.icon name="arrow-down" />
      </Button.button>
    </span>
    """
  end

  @doc """
  A visible place to drop in a `sortable/1`, for an empty list or a list that only collects.
  A drop on it adds to the end.

      <.sortable id="archive" key="archive" group="mail" on_drop="archive">
        <.drop_zone variant="target">
          Drop here to archive
          <:actions><.button size="xs" phx-click="archive-all">All</.button></:actions>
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
  slot(:actions, doc: "A control at the end.")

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
      <span :if={@actions != []} class="lui-drop-zone-action">{render_slot(@actions)}</span>
    </div>
    """
  end
end
