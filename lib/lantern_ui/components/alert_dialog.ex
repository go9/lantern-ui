defmodule LanternUI.Components.AlertDialog do
  @moduledoc """
  `alert_dialog/1` asks before something that cannot be undone.

  It is a `modal` that has to be answered: a click outside does nothing, and the safe answer
  has the focus.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Modal

  @doc """
  A question with two answers. `LanternUI.open_dialog/1` and `close_dialog/1` open and close it.
  Say in the title what happens, and on the buttons what they do:

      <.button color="danger" phx-click={LanternUI.open_dialog("delete-project")}>Delete</.button>

      <.alert_dialog id="delete-project">
        <:title>Delete Website?</:title>
        <:description>Its 12 tickets are deleted too. This cannot be undone.</:description>
        <:cancel>
          <.button phx-click={LanternUI.close_dialog("delete-project")}>Keep it</.button>
        </:cancel>
        <:action>
          <.button variant="solid" color="danger" phx-click="delete-project">Delete</.button>
        </:action>
      </.alert_dialog>

  Escape closes it without doing anything, and the focus goes back to where it was.
  """
  attr(:id, :string, required: true, doc: "DOM id, for `open_dialog` and `close_dialog`.")

  attr(:open, :boolean,
    default: false,
    doc: "Whether it is open. A change on the server opens or closes it."
  )

  attr(:on_close, Phoenix.LiveView.JS,
    default: nil,
    doc: "Runs when it closes, unless the server closed it with `open`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the window.")
  attr(:rest, :global, doc: "HTML attributes for the element around the window.")

  slot(:title, required: true, doc: "The question.")
  slot(:description, required: true, doc: "What happens, and that it cannot be undone.")
  slot(:cancel, required: true, doc: "The button that does nothing. It has the focus first.")
  slot(:action, required: true, doc: "The button that does it.")

  def alert_dialog(assigns) do
    ~H"""
    <Modal.modal
      id={@id}
      open={@open}
      on_close={@on_close}
      close_on_outside_click={false}
      hide_close_button
      role="alertdialog"
      aria-labelledby={"#{@id}-title"}
      aria-describedby={"#{@id}-description"}
      data-initial-focus=".lui-alert-dialog-cancel :is(a, button)"
      class={Class.merge(["lui-alert-dialog", @class])}
      {@rest}
    >
      <h2 id={"#{@id}-title"} class="lui-modal-title">{render_slot(@title)}</h2>
      <div id={"#{@id}-description"} class="lui-alert-dialog-description">
        {render_slot(@description)}
      </div>
      <div class="lui-alert-dialog-actions">
        <div class="lui-alert-dialog-cancel">{render_slot(@cancel)}</div>
        <div class="lui-alert-dialog-action">{render_slot(@action)}</div>
      </div>
    </Modal.modal>
    """
  end
end
