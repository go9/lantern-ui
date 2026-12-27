defmodule LanternUI.Components.SecretDialog do
  @moduledoc """
  `secret_dialog/1` shows a new secret one time, such as an API key or recovery codes.
  `inline_secret/1` does it in the page, without a window.

  The secret goes from the server to the browser and nowhere else: it is not in the assigns, not
  in the markup, and the page forgets it when people are done with it.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.CopyButton
  alias LanternUI.Components.Modal
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Put it on the page:

      <.secret_dialog id="new-key" title="Copy your new key">
        You will not see it again. Keep it where your team keeps its secrets.
      </.secret_dialog>

  Then send the secret when you have it:

      def handle_event("create_key", _params, socket) do
        {:ok, _key, secret} = Keys.create(socket.assigns.current_scope)
        {:noreply, LanternUI.show_secret(socket, "new-key", secret)}
      end

  Only its own button closes it. A secret can have more than one line. `:more` is for what people
  do with it, such as a command:

      <.secret_dialog id="codes" title="Your recovery codes" on_close="codes_saved">
        Each one works once.
        <:more><.button href={~p"/help/codes"} variant="link">How they work</.button></:more>
      </.secret_dialog>
  """
  attr(:id, :string, required: true, doc: "DOM id. `LanternUI.show_secret` opens it by this id.")
  attr(:title, :string, required: true, doc: "What it is.")

  attr(:done, :string,
    default: nil,
    doc: "Text of the button that closes it. Without it: `I have copied it`."
  )

  attr(:on_close, :any,
    default: nil,
    doc: "Event or `Phoenix.LiveView.JS` command for when it closes."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the window.")

  attr(:rest, :global,
    doc:
      "HTML attributes for the element around the window. `phx-target` is where `on_close` goes."
  )

  slot(:inner_block,
    required: true,
    doc: "One or two sentences: it shows only once, keep it safe."
  )

  slot(:more, doc: "Under the secret: what to do with it.")

  def secret_dialog(%{on_close: event} = assigns) when is_binary(event),
    do: assigns |> assign(:on_close, JS.push(event)) |> secret_dialog()

  def secret_dialog(assigns) do
    ~H"""
    <Modal.modal
      id={@id}
      title={@title}
      on_close={@on_close}
      prevent_closing
      class={Class.merge(["lui-secret-dialog", @class])}
      {@rest}
    >
      <:description>{render_slot(@inner_block)}</:description>
      <div id={"#{@id}-secret"} class="lui-secret" phx-hook="LanternSecretDialog">
        <code id={"#{@id}-secret-value"} data-secret phx-update="ignore" tabindex="0"></code>
        <CopyButton.copy_button id={"#{@id}-secret-copy"} value="" variant="outline">
          {Shared.translate("Copy")}
        </CopyButton.copy_button>
      </div>
      {render_slot(@more)}
      <:footer>
        <Button.button variant="solid" phx-click={LanternUI.close(@id)}>
          {@done || Shared.translate("I have copied it")}
        </Button.button>
      </:footer>
    </Modal.modal>
    """
  end

  @doc """
  The same in the page, such as above the table of keys. It takes no room until
  `LanternUI.show_secret` sends the secret:

      <.inline_secret id="new-key" title="Copy your new key">
        You will not see it again.
      </.inline_secret>

  It stays until people press its button, and then runs `on_close`. In a modal or a sheet it also
  goes, for good, when that closes.
  """
  attr(:id, :string, required: true, doc: "DOM id. `LanternUI.show_secret` opens it by this id.")
  attr(:title, :string, required: true, doc: "What it is.")

  attr(:done, :string,
    default: nil,
    doc: "Text of the button that closes it. Without it: `I have copied it`."
  )

  attr(:on_close, :any,
    default: nil,
    doc: "Event or `Phoenix.LiveView.JS` command for when it closes."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes. `phx-target` is where `on_close` goes.")
  slot(:inner_block, doc: "One sentence: it shows only once, keep it safe.")

  def inline_secret(%{on_close: event} = assigns) when is_binary(event),
    do: assigns |> assign(:on_close, JS.push(event)) |> inline_secret()

  def inline_secret(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-inline-secret", @class])}
      role="group"
      aria-labelledby={"#{@id}-title"}
      phx-hook="LanternSecretDialog"
      phx-mounted={JS.ignore_attributes("hidden")}
      hidden
      {@rest}
    >
      <p class="lui-inline-form-text">
        <strong id={"#{@id}-title"}>{@title}</strong> {render_slot(@inner_block)}
      </p>
      <div class="lui-secret">
        <code id={"#{@id}-value"} data-secret phx-update="ignore" tabindex="0"></code>
        <CopyButton.copy_button id={"#{@id}-copy"} value="" variant="outline">
          {Shared.translate("Copy")}
        </CopyButton.copy_button>
      </div>
      <Button.button
        type="button"
        phx-click={LanternUI.close(@on_close || %JS{}, @id)}
        phx-target={@rest[:"phx-target"]}
      >
        {@done || Shared.translate("I have copied it")}
      </Button.button>
    </div>
    """
  end
end
