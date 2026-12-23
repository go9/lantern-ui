defmodule LanternUI.Components.AlertDialog do
  @moduledoc """
  `alert_dialog/1` asks before something that cannot be undone.

  It is a `modal` that has to be answered: a click outside does nothing, and the safe answer
  has the focus.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Modal
  alias LanternUI.Shared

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

  For what cannot come back at all, ask for its name. The action button then needs no
  `phx-click`: it unlocks when the name is right, and sends `on_confirm`:

      <.alert_dialog
        id="delete-workspace"
        confirm={@workspace.name}
        on_confirm="delete-workspace"
        error={@delete_error}
      >
        <:title>Delete this workspace?</:title>
        <:description>All 40 projects are deleted too.</:description>
        <:cancel>
          <.button phx-click={LanternUI.close_dialog("delete-workspace")}>Keep it</.button>
        </:cancel>
        <:action><.button variant="solid" color="danger">Delete</.button></:action>
      </.alert_dialog>

  Check the name on the server too: `%{"confirm" => name}`. With an `error` it stays open, with
  what people typed.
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

  attr(:confirm, :string,
    default: nil,
    doc: "What people must type before the action unlocks. Needs an `on_confirm`."
  )

  attr(:on_confirm, :any,
    default: nil,
    doc: "Event of the action when there is a `confirm`. For a component: `JS.push/2`."
  )

  attr(:error, :string, default: nil, doc: "Why it did not work. Shows under the field.")
  attr(:class, :any, default: nil, doc: "Extra classes on the window.")
  attr(:rest, :global, doc: "HTML attributes for the element around the window.")

  slot(:title, required: true, doc: "The question.")
  slot(:description, required: true, doc: "What happens, and that it cannot be undone.")

  slot(:cancel,
    required: true,
    doc: "The button that does nothing. It has the focus first, or the field of `confirm`."
  )

  slot(:action, required: true, doc: "The button that does it.")

  def alert_dialog(%{confirm: name, on_confirm: nil}) when is_binary(name),
    do: raise(ArgumentError, ~s(<.alert_dialog confirm="…"> needs an on_confirm))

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
      data-initial-focus={if @confirm, do: "input", else: ".lui-alert-dialog-cancel :is(a, button)"}
      class={Class.merge(["lui-alert-dialog", @class])}
      {@rest}
    >
      <h2 id={"#{@id}-title"} class="lui-modal-title">{render_slot(@title)}</h2>
      <div id={"#{@id}-description"} class="lui-alert-dialog-description">
        {render_slot(@description)}
      </div>
      <div
        id={"#{@id}-answer"}
        class="lui-alert-dialog-answer"
        phx-hook={@confirm && "LanternConfirm"}
        data-confirm={@confirm}
      >
        <%!-- Cancel is a submit button too, as in HTML, so the buttons stay out of the form. --%>
        <form :if={@confirm} id={"#{@id}-form"} phx-submit={@on_confirm}>
          <Form.input
            id={"#{@id}-confirm"}
            name="confirm"
            value=""
            label={Shared.translate("Type “%{name}” to confirm", name: @confirm)}
            errors={List.wrap(@error)}
            autocomplete="off"
            autocapitalize="off"
            spellcheck="false"
          />
        </form>
        <div class="lui-alert-dialog-actions">
          <div class="lui-alert-dialog-cancel">{render_slot(@cancel)}</div>
          <div class="lui-alert-dialog-action">{render_slot(@action)}</div>
        </div>
      </div>
    </Modal.modal>
    """
  end
end
