defmodule LanternUI.Components.Sheet do
  @moduledoc """
  `sheet/1` is a panel that slides in from an edge of the screen.

  Use it for filters or the details of a row, when people need to see the page beside it.
  For a short task use `modal`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared

  @doc """
  A panel at an edge. `LanternUI.open_dialog/1` and `close_dialog/1` open and close it:

      <.button phx-click={LanternUI.open_dialog("filters")}>Filters</.button>

      <.sheet id="filters" title="Filters">
        <.checkbox name="open" label="Only open" checked />
        <:footer>
          <.button phx-click={LanternUI.close_dialog("filters")}>Done</.button>
        </:footer>
      </.sheet>

  The server can own the state. Then `on_close` tells it that people closed the sheet:

      <.sheet id="order" title="Order" open={@order != nil} on_close={JS.push("close-order")}>
        Loaded when it opens
      </.sheet>

  With `modal={false}` it does not block the page: no dark layer, and everything beside it works.
  So people can go through a list while the details change. Tab leaves the sheet too, and Escape
  closes it only from inside:

      <.sheet id="ticket" title={@ticket.title} modal={false}>{@ticket.body}</.sheet>

  The content scrolls between the header and the footer. The focus goes to the first field and
  back to where it was after closing. Without a `title`, the first heading inside is the name for
  screen readers. Without a heading, give it an `aria-label`.
  """
  attr(:id, :string, required: true, doc: "DOM id, for `open_dialog` and `close_dialog`.")
  attr(:title, :string, default: nil, doc: "Heading, and the name for screen readers.")

  attr(:placement, :string,
    default: "right",
    values: ~w(left right top bottom),
    doc: "The edge it slides in from."
  )

  attr(:open, :boolean,
    default: false,
    doc: "Whether it is open. A change on the server opens or closes it."
  )

  attr(:on_close, Phoenix.LiveView.JS,
    default: nil,
    doc: "Runs when it closes, unless the server closed it with `open`."
  )

  attr(:modal, :boolean,
    default: true,
    doc: "`false` leaves the page beside it in use. A click there does not close it."
  )

  attr(:close_on_outside_click, :boolean, default: true, doc: "Close with a click outside.")

  attr(:prevent_closing, :boolean,
    default: false,
    doc: "Only your own button closes it: no Escape, no click outside, no close button."
  )

  attr(:hide_close_button, :boolean, default: false, doc: "Leave out the button in the corner.")

  attr(:class, :any,
    default: nil,
    doc: "Extra classes on the panel. At the side it is at most 28rem wide."
  )

  attr(:controlled, :boolean, default: false, doc: "Deprecated. `open` alone does it.")
  attr(:on_change, :string, default: nil, doc: "Deprecated. Use `on_close`.")

  attr(:rest, :global,
    doc: "HTML attributes. `role` and `aria-*` names go to the panel, the rest around it."
  )

  slot(:header, doc: "Your own header. `title` is then only the name for screen readers.")
  slot(:footer, doc: "Buttons that stay in view.")
  slot(:inner_block, required: true, doc: "The content.")

  def sheet(assigns) do
    Deprecated.warn_attrs(:sheet, assigns, controlled: "open alone", on_change: "on_close")

    assigns = assign(assigns, :modal, assigns.modal != false)

    ~H"""
    <div
      id={@id}
      class="lui-sheet"
      popover="manual"
      phx-hook="LanternSheet"
      phx-mounted={Shared.ignore_popup_attrs("dialog")}
      data-zag
      data-open={@open}
      data-placement={@placement || "right"}
      data-modal={!@modal && "false"}
      data-close-on-outside={@modal && @close_on_outside_click != false}
      data-prevent-closing={@prevent_closing}
      data-on-close={@on_close}
      data-on-change={@on_change}
      hidden={!@open}
      {Shared.around_dialog_attrs(@rest)}
    >
      <div
        :if={@modal}
        class="lui-sheet-backdrop"
        id={"dialog:#{@id}:backdrop"}
        data-scope="dialog"
        data-part="backdrop"
      >
      </div>
      <div id={"dialog:#{@id}:positioner"} data-scope="dialog" data-part="positioner">
        <div
          class={Class.merge(["lui-sheet-panel", @class])}
          id={"dialog:#{@id}:content"}
          data-scope="dialog"
          data-part="content"
          aria-modal={@modal && "true"}
          {Shared.dialog_attrs(@rest, role: "dialog", "aria-label": @title)}
        >
          <header
            :if={@header != [] || @title || !(@hide_close_button || @prevent_closing)}
            class="lui-sheet-header"
          >
            <h2 :if={@title && @header == []} class="lui-sheet-title">{@title}</h2>
            <div :if={@header != []} class="lui-sheet-heading">{render_slot(@header)}</div>
            <Button.button
              :if={!@hide_close_button && !@prevent_closing}
              type="button"
              size="icon-sm"
              variant="ghost"
              class="lui-sheet-close"
              id={"dialog:#{@id}:close"}
              data-scope="dialog"
              data-part="close-trigger"
              data-no-autofocus
              aria-label={Shared.translate("Close")}
            >
              <Icon.icon name="x-mark" />
            </Button.button>
          </header>
          <div class="lui-sheet-body">{render_slot(@inner_block)}</div>
          <footer :if={@footer != []} class="lui-sheet-footer">{render_slot(@footer)}</footer>
        </div>
      </div>
    </div>
    """
  end
end
