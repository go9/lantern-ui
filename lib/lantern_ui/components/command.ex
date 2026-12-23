defmodule LanternUI.Components.Command do
  @moduledoc """
  `command/1` is a palette that people open with ⌘K to find something or run an action.

  It holds `command_item/1`s, on their own or in a `command_group/1`, and a `command_empty/1` for
  when nothing matches.

  The server searches: it gets the text and renders the items that match. With `on_search={nil}`
  the palette filters its own items.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @doc """
  A dialog with a search input above a list of items.

      <.command id="search" label="Search tickets" on_search="search" on_select="open">
        <.command_item :for={ticket <- @tickets} value={ticket.id}>{ticket.title}</.command_item>
        <.command_empty :if={@tickets == []}>No ticket matches.</.command_empty>
      </.command>

  The server answers both events:

      def handle_event("search", %{"query" => query}, socket) do
        {:noreply, assign(socket, tickets: Tickets.search(query))}
      end

      def handle_event("open", %{"value" => id}, socket) do
        {:noreply, push_navigate(socket, to: "/tickets/" <> id)}
      end

  ⌘K or Ctrl+K opens it, and so does a button:

      <.button phx-click={LanternUI.open("search")}>Search</.button>

  A fixed list of actions needs no search on the server, only items with their own `phx-click`.
  Give a second palette on the page another `hotkey`, or none:

      <.command id="actions" label="Actions" on_search={nil} hotkey={nil}>
        <.command_item phx-click="new_ticket">New ticket</.command_item>
        <.command_item phx-click="invite">Invite someone</.command_item>
      </.command>

  Focus stays in the input, and Tab stays inside. The first item is marked, so Enter runs it.

  An item can open a `:page` inside the palette. `keep_open` leaves the palette open then:

      <.command id="help" label="Help" on_search={nil} hotkey={nil}>
        <.command_item keep_open phx-click="ask">Ask how to print</.command_item>
        <:page :if={@answer}>
          <.button size="sm" phx-click="back">Back</.button>
          <p>{@answer}</p>
        </:page>
      </.command>

  Opening the palette sends `on_search` with an empty query: a good moment to take the page away.

  `on_tab` does a second thing with what people typed. Show the key on the item that it belongs to:

      <.command id="find" label="Find or ask" on_tab="ask" on_search="search" hotkey={nil}>
        <.command_item keep_open phx-click="ask">Ask “{@query}”<:shortcut>Tab</:shortcut></.command_item>
      </.command>
  """
  attr(:id, :string,
    required: true,
    doc: "Id, for `LanternUI.open/1` and `close/1`."
  )

  attr(:open, :boolean,
    default: false,
    doc:
      "Opens or closes it when it changes. To open one that people closed themselves, use " <>
        "`LanternUI.open/2`."
  )

  attr(:label, :string, default: nil, doc: "Accessible name. Without it: `Command palette`.")

  attr(:placeholder, :string,
    default: nil,
    doc: "Shown in the empty input. Without it: `Type a command or search…`."
  )

  attr(:on_search, :any,
    default: "command_search",
    doc:
      "Event with `%{\"query\" => text}`, sent on open and while people type. The LiveView " <>
        "has to handle it. With `nil` the given items are filtered in the browser."
  )

  attr(:debounce, :integer,
    default: 200,
    doc: "Milliseconds without a key before `on_search` is sent."
  )

  attr(:on_select, :any,
    default: "command_select",
    doc:
      "Event with `%{\"value\" => value}` when an item without a `phx-click` is chosen. " <>
        "With ⌘ or Ctrl held, `\"mod\" => true` comes with it, for a second way to open. " <>
        "`nil` sends none."
  )

  attr(:on_tab, :string,
    default: nil,
    doc:
      "Event with `%{\"query\" => text}` for Tab in the field, once there is text. The palette " <>
        "stays open. Without it Tab moves the focus."
  )

  attr(:target, :any,
    default: nil,
    doc: "`@myself`, when a LiveComponent renders it and handles the events."
  )

  attr(:hotkey, :any,
    default: "k",
    doc: "Key that opens and closes it with ⌘ or Ctrl. `nil` for none."
  )

  attr(:loading, :boolean, default: false, doc: "Shows a spinner above the items.")
  attr(:close_on_select, :boolean, default: true, doc: "Close when an item is chosen.")
  attr(:close_on_esc, :boolean, default: true, doc: "Close on Escape.")

  attr(:close_on_outside_click, :boolean,
    default: true,
    doc: "Close on a click beside the panel."
  )

  attr(:class, :any, default: nil, doc: "Extra classes for the panel.")
  attr(:container_class, :any, default: nil, doc: "Extra classes for the overlay around it.")
  attr(:backdrop_class, :any, default: nil, doc: "Extra classes for the backdrop.")
  attr(:rest, :global, doc: "HTML attributes for the overlay.")

  slot(:inner_block, required: true, doc: "Items, groups, separators and the empty text.")
  slot(:footer, doc: "Stays under the list, for hints or a count.")

  slot(:page,
    doc:
      "Takes the place of the field and the list, such as an answer with a button to go back. " <>
        "The field keeps its text for then."
  )

  def command(assigns) do
    assigns =
      Shared.put_defaults(assigns, __MODULE__, :command, [:on_search, :on_select, :hotkey])

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-command", @container_class])}
      popover="manual"
      phx-hook="LanternCommand"
      data-open={@open}
      data-hotkey={@hotkey}
      data-debounce={@debounce}
      phx-target={@target}
      data-on-search={@on_search}
      data-on-select={@on_select}
      data-on-tab={@on_tab}
      data-close-on-esc={@close_on_esc}
      data-close-on-outside={@close_on_outside_click}
      data-close-on-select={@close_on_select}
      hidden={!@open}
      {@rest}
    >
      <div class={Class.merge(["lui-command-backdrop", @backdrop_class])} data-part="backdrop"></div>
      <div
        class={Class.merge(["lui-command-panel", @class])}
        data-part="panel"
        role="dialog"
        aria-modal="true"
        aria-label={@label || Shared.translate("Command palette")}
      >
        <div class="lui-command-header" hidden={@page != []}>
          <Icon.icon name="magnifying-glass" class="lui-command-search-icon" />
          <input
            type="text"
            id={"#{@id}-input"}
            class="lui-command-input"
            data-part="input"
            placeholder={@placeholder || Shared.translate("Type a command or search…")}
            autocomplete="off"
            spellcheck="false"
            aria-label={@label || Shared.translate("Command palette")}
            role="combobox"
            aria-expanded="true"
            aria-autocomplete="list"
            aria-controls={"#{@id}-list"}
            aria-keyshortcuts={@on_tab && "Tab"}
          />
          <kbd class="lui-command-esc" aria-hidden="true">esc</kbd>
        </div>

        <div
          class="lui-command-loading"
          data-part="loading"
          role="status"
          aria-label={Shared.translate("Loading results")}
          hidden={!@loading}
        >
          <span class="lui-command-spinner" aria-hidden="true"></span>
        </div>

        <div
          id={"#{@id}-list"}
          class="lui-command-list"
          data-part="list"
          hidden={@page != []}
          role="listbox"
          aria-label={@label || Shared.translate("Command palette")}
        >
          {render_slot(@inner_block)}
        </div>

        <div :if={@page != []} class="lui-command-page" data-part="page">{render_slot(@page)}</div>
        <p class="lui-sr-only" data-part="status" role="status"></p>
        <div :if={@footer != []} class="lui-command-footer">{render_slot(@footer)}</div>
      </div>
    </div>
    """
  end

  @doc """
  Items under a heading.

      <.command_group label="Projects">
        <.command_item value="website">Website</.command_item>
      </.command_group>
  """
  attr(:id, :any, default: nil, doc: "Id. A generated one stays the same across patches.")
  attr(:label, :string, default: nil, doc: "The heading.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The items.")

  def command_group(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "cmd-group")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-command-group", @class])}
      data-part="group"
      role="group"
      aria-label={@label}
      {@rest}
    >
      <div :if={@label} class="lui-command-group-label">{@label}</div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  One thing to choose. It sends its `value` with the palette's `on_select`, or runs its own
  `phx-click` instead.

      <.command_item value="invite">Invite someone</.command_item>

      <.command_item phx-click="new_ticket">
        <:icon><.icon name="plus" /></:icon>
        New ticket
        <:description>In the current project</:description>
        <:shortcut>N</:shortcut>
      </.command_item>
  """
  attr(:id, :any,
    default: nil,
    doc: "Id. Set it on search results, so that the marked item survives new ones."
  )

  attr(:value, :any, default: nil, doc: "What `on_select` sends.")
  attr(:disabled, :boolean, default: false, doc: "Dims it. The arrow keys pass over it.")

  attr(:keep_open, :boolean,
    default: false,
    doc: "The palette stays open when it is chosen, whatever `close_on_select` says."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:inner_block, required: true, doc: "The text.")
  slot(:icon, doc: "Icon or avatar before the text.")
  slot(:description, doc: "Second, quieter line.")
  slot(:shortcut, doc: "Key at the end. It does not bind the key.")

  def command_item(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "cmd-item")

    ~H"""
    <button
      type="button"
      id={@id}
      class={Class.merge(["lui-command-item", @class])}
      data-part="item"
      data-keep-open={@keep_open}
      data-value={@value}
      role="option"
      aria-selected="false"
      aria-disabled={@disabled && "true"}
      disabled={@disabled}
      tabindex="-1"
      {@rest}
    >
      <span :for={slot <- @icon} class="lui-command-item-icon">{render_slot(slot)}</span>
      <span class="lui-command-item-body">
        <span class="lui-command-item-label">{render_slot(@inner_block)}</span>
        <span :for={slot <- @description} class="lui-command-item-description">
          {render_slot(slot)}
        </span>
      </span>
      <span :for={slot <- @shortcut} class="lui-command-shortcut">{render_slot(slot)}</span>
    </button>
    """
  end

  @doc """
  Says that nothing matches. It hides itself while there are items.

      <.command_empty :if={@results == []}>No project has that name.</.command_empty>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The text.")

  def command_empty(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-command-empty", @class])}
      data-part="empty"
      role="presentation"
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A line between items or groups.

      <.command_separator />
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def command_separator(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-command-separator", @class])}
      data-part="separator"
      aria-hidden="true"
      {@rest}
    >
    </div>
    """
  end
end
