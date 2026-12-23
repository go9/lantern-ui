defmodule LanternUI.Components.Modal do
  @moduledoc """
  `modal/1` is a window over the page that keeps the focus until it is closed.

  Use `alert_dialog` for a yes or no before something that cannot be undone, and `sheet` when
  people need to see the page beside it.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared

  @doc """
  A window over the page. `LanternUI.open_dialog/1` and `close_dialog/1` open and close it:

      <.button phx-click={LanternUI.open_dialog("rename")}>Rename</.button>

      <.modal id="rename" title="Rename the project">
        <form phx-submit="rename">
          <.input name="name" label="New name" value={@name} />
          <.button variant="solid">Rename</.button>
        </form>
      </.modal>

  From the server that is `LanternUI.close_dialog(socket, "rename")`. The server can also own
  the state. Then `on_close` tells it that people closed the window:

      <.modal id="edit" title="Edit" open={@editing} on_close={JS.push("stop-editing")}>
        Loaded when it opens
      </.modal>

  The focus goes to the first field, or to the element with `autofocus`, and back to where it
  was after closing. Without a `title`, the first heading inside is the name for screen readers.
  Without a heading, give it an `aria-label`.
  """
  attr(:id, :string, required: true, doc: "DOM id, for `open_dialog` and `close_dialog`.")
  attr(:title, :string, default: nil, doc: "Heading, and the name for screen readers.")

  attr(:open, :boolean,
    default: false,
    doc: "Whether it is open. A change on the server opens or closes it."
  )

  attr(:on_close, Phoenix.LiveView.JS,
    default: nil,
    doc: "Runs when it closes, unless the server closed it with `open`."
  )

  attr(:close_on_outside_click, :boolean, default: true, doc: "Close with a click outside.")

  attr(:prevent_closing, :boolean,
    default: false,
    doc: "Only your own button closes it: no Escape, no click outside, no close button."
  )

  attr(:hide_close_button, :boolean, default: false, doc: "Leave out the button in the corner.")

  attr(:placement, :string,
    default: "center",
    values: ~w(center top),
    doc: "`top` keeps the top edge still when the content changes height."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the window. It is at most 28rem wide.")
  attr(:aria_label, :string, default: nil, doc: "Deprecated. Use `aria-label`.")
  attr(:aria_labelledby, :string, default: nil, doc: "Deprecated. Use `aria-labelledby`.")

  attr(:rest, :global,
    doc: "HTML attributes. `role` and `aria-*` names go to the window, the rest around it."
  )

  slot(:inner_block, required: true, doc: "The content.")

  def modal(assigns) do
    Deprecated.warn_attrs(:modal, assigns,
      aria_label: "aria-label",
      aria_labelledby: "aria-labelledby"
    )

    ~H"""
    <div
      id={@id}
      class="lui-modal"
      popover="manual"
      phx-hook="LanternModal"
      phx-mounted={Shared.ignore_popup_attrs("dialog")}
      data-zag
      data-open={@open}
      data-close-on-outside={@close_on_outside_click != false}
      data-prevent-closing={@prevent_closing}
      data-on-close={@on_close}
      data-placement={@placement || "center"}
      hidden={!@open}
      {Shared.around_dialog_attrs(@rest)}
    >
      <div
        class="lui-modal-backdrop"
        id={"dialog:#{@id}:backdrop"}
        data-scope="dialog"
        data-part="backdrop"
      >
      </div>
      <div id={"dialog:#{@id}:positioner"} data-scope="dialog" data-part="positioner">
        <div
          class={Class.merge(["lui-modal-panel", @class])}
          id={"dialog:#{@id}:content"}
          data-scope="dialog"
          data-part="content"
          aria-modal="true"
          {Shared.dialog_attrs(@rest,
            role: "dialog",
            "aria-label": @aria_label,
            "aria-labelledby": @aria_labelledby || (@title && "dialog:#{@id}:title")
          )}
        >
          <Button.button
            :if={!@hide_close_button && !@prevent_closing}
            type="button"
            size="icon-sm"
            variant="ghost"
            class="lui-modal-close"
            id={"dialog:#{@id}:close"}
            data-scope="dialog"
            data-part="close-trigger"
            data-no-autofocus
            aria-label={Shared.translate("Close")}
          >
            <Icon.icon name="x-mark" />
          </Button.button>
          <h2 :if={@title} id={"dialog:#{@id}:title"} class="lui-modal-title">{@title}</h2>
          {render_slot(@inner_block)}
        </div>
      </div>
    </div>
    """
  end
end
