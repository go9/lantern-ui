defmodule LanternUI.Components.MessageScroller do
  @moduledoc """
  A chat transcript that follows new messages until the reader scrolls up.

  Put `message_scroller_item/1` elements in `message_scroller/1`, each with a
  `message/1`. When the reader scrolls away, a "Jump to latest" button appears.
  The `LanternMessageScroller` hook watches for added and streamed content, so
  the host only updates its assigns.

  `on_seen` names a LiveView event pushed with `%{"message_id" => id}` (the
  `message_id` of the last item) when the reader has that item in view: the
  viewport is at the bottom and the page is visible. A message appended while
  the reader is scrolled up is not reported until they reach it, so a host can
  advance a read cursor without marking unseen messages read. Each id is
  reported once per mount; treat the event as "seen up to", never move a
  cursor backwards, and re-check it server-side.

  See the [Chat Kit guide](https://github.com/go9/lantern-ui/blob/main/docs/chat-kit.md)
  for the composed API and accessibility behavior.
  """

  use Phoenix.Component
  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Shared

  @doc """
  Renders the scrolling transcript. Give it a height, or put it in a flex column.

      <.message_scroller id="conversation" label="Conversation" style="height: 24rem">
        <.message_scroller_item id="message-1">
          <.message>Welcome.</.message>
        </.message_scroller_item>
      </.message_scroller>

  Mark where the new ones start with a `separator/1` in an item of its own:

      <.message_scroller_item :if={@unread} id="unread"><.separator text="New" /></.message_scroller_item>
  """
  attr(:id, :string, required: true, doc: "DOM id, needed by the hook.")

  attr(:label, :string,
    default: nil,
    doc: "Name of the region for screen readers, `Messages` without one."
  )

  attr(:follow, :boolean,
    default: true,
    doc:
      "Start at the newest message and stay there. With `false` it starts at the top, " <>
        "and follows once the reader scrolls to the end."
  )

  attr(:peek, :integer,
    default: 40,
    doc: "Pixels kept above a new `scroll_anchor` item, so the previous message still shows."
  )

  attr(:busy, :boolean,
    default: false,
    doc: "Set while an answer streams in; screen readers wait until it is complete."
  )

  attr(:on_seen, :string,
    default: nil,
    doc: "LiveView event pushed with the `message_id` of the last item once it is in view."
  )

  attr(:on_earlier, :any,
    default: nil,
    doc:
      "Event or `JS` command of a button at the top that loads earlier messages. Leave it out when " <>
        "there are none. The reader keeps their place."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the root.")

  attr(:rest, :global,
    doc: "Other HTML attributes on the root. `phx-target` is where `on_seen` goes."
  )

  slot(:inner_block, required: true, doc: "`message_scroller_item/1` elements.")

  def message_scroller(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-message-scroller", @class])}
      phx-hook="LanternMessageScroller"
      data-part="scroller"
      data-follow={to_string(@follow != false)}
      data-peek={@peek}
      data-on-seen={@on_seen}
      {@rest}
    >
      <div
        class="lui-message-scroller-viewport"
        data-part="viewport"
        role="region"
        aria-label={@label || Shared.translate("Messages")}
        tabindex="0"
      >
        <div
          class="lui-message-scroller-content"
          data-part="content"
          role="log"
          aria-live="polite"
          aria-relevant="additions"
          aria-busy={to_string(@busy == true)}
        >
          <Button.button
            :if={@on_earlier}
            type="button"
            size="sm"
            variant="ghost"
            class="lui-message-scroller-earlier"
            data-part="earlier"
            phx-click={@on_earlier}
          >
            {Shared.translate("Earlier messages")}
          </Button.button>
          {render_slot(@inner_block)}
        </div>
      </div>
      <div class="lui-message-scroller-raft" data-part="raft">
        <button
          class="lui-message-scroller-button"
          data-part="jump-latest"
          type="button"
          data-active="false"
        >
          <svg
            viewBox="0 0 16 16"
            width="14"
            height="14"
            aria-hidden="true"
            fill="none"
            stroke="currentColor"
            stroke-width="1.5"
          ><path d="M3 6l5 5 5-5" /></svg>
          <span>{Shared.translate("Jump to latest")}</span>
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders one item of the transcript.

      <.message_scroller_item id="message-7" message_id="7" scroll_anchor>
        <.message>Here is what I found.</.message>
      </.message_scroller_item>
  """
  attr(:id, :string, default: nil, doc: "DOM id. Give items stable ids.")
  attr(:message_id, :string, default: nil, doc: "The id `on_seen` reports.")

  attr(:scroll_anchor, :boolean,
    default: false,
    doc: "When this item is added, scroll to its start instead of to the bottom."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the item.")
  attr(:rest, :global, doc: "Other HTML attributes on the item.")
  slot(:inner_block, required: true, doc: "Usually one `message/1`.")

  def message_scroller_item(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-message-scroller-item", @class])}
      data-part="item"
      data-message-id={@message_id}
      data-scroll-anchor={@scroll_anchor || nil}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end
end
