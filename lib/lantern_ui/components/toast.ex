defmodule LanternUI.Components.Toast do
  @moduledoc """
  `toast_group/1` is where toasts appear. Render it once, in your layout, and send messages
  with `LanternUI.send_toast/4`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  Toast messages in one stack. Pass `flash` and the `:info` and `:error` flashes show here too.

      <.toast_group id="toasts" flash={@flash} />

  In an event, send a toast. `title`, `duration` in milliseconds (`0` stays) and one
  `action` are optional:

      LanternUI.send_toast(socket, :success, "Project archived.",
        action: %{label: "Undo", event: "undo"}
      )

  When the connection to the server is lost, a toast says so until it is back.

  Hovering or focusing the stack opens it and stops the timers.

  Toasts show above every Lantern dialog and can be used there. Above a `dialog` element that
  your own code opens with `showModal()` they show too, but the browser lets nobody click them.
  """
  attr(:id, :string,
    default: nil,
    doc: "DOM id, generated when left out. With one, toasts stay when the page connects again."
  )

  attr(:placement, :string,
    default: "top-right",
    values: ~w(top-left top-center top-right bottom-left bottom-center bottom-right),
    doc: "Corner or edge of the screen."
  )

  attr(:max, :integer, default: 3, doc: "Cards visible while the stack is closed, 1 to 10.")

  attr(:flash, :map,
    default: %{},
    doc: "The flash map. `:info` and `:error` show as toasts that stay until closed."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes for the stack.")

  def toast_group(assigns) do
    flash = assigns.flash || %{}

    flashes =
      for {key, title} <- [info: Shared.translate("Notice"), error: Shared.translate("Error")],
          message = Map.get(flash, key) || Map.get(flash, to_string(key)),
          do: %{key: to_string(key), title: title, message: message}

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "toasts")
      |> assign(
        flashes: flashes,
        placement: assigns.placement || "top-right",
        max: (assigns.max || 3) |> max(1) |> min(10)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-toasts", @class])}
      popover="manual"
      phx-hook="LanternToast"
      data-placement={@placement}
      data-max={@max}
      data-close={Shared.translate("Close notification")}
      data-offline={Shared.translate("Connection lost. Trying again…")}
      aria-live="polite"
      {@rest}
    >
      <div class="lui-toast-layer" data-part="flashes">
        <div
          :for={toast <- @flashes}
          class="lui-toast lui-toast-in"
          data-kind={toast.key}
          data-flash-key={toast.key}
        >
          <div class="lui-toast-header">
            <strong class="lui-toast-title">{toast.title}</strong>
            <button
              type="button"
              class="lui-toast-close"
              data-part="close"
              aria-label={Shared.translate("Close notification")}
              phx-click="lv:clear-flash"
              phx-value-key={toast.key}
            >×</button>
          </div>
          <div class="lui-toast-body">
            <p class="lui-toast-message">{toast.message}</p>
          </div>
        </div>
      </div>
      <div id={"#{@id}-client"} class="lui-toast-layer" data-part="client" phx-update="ignore"></div>
    </div>
    """
  end
end
