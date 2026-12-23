defmodule LanternUI.Components.BrowserStorage do
  @moduledoc """
  Keeps a small value of a page in the browser, for one person on one device: what they dismissed,
  the tabs they had open, a filter.

  The page owns the value while it is open. For something that should follow people to their other
  devices, keep it in the database.
  """
  use Phoenix.Component

  @doc """
  Sends what the browser kept, when the page opens and after a lost connection:

      <.browser_storage key={"news:\#{@user.id}"} on_load="kept" />

  Nothing is sent when nothing was kept. `LanternUI.store/3` keeps a new value:

      def handle_event("kept", %{"value" => ids}, socket) when is_list(ids),
        do: {:noreply, assign(socket, dismissed: ids)}

      def handle_event("dismiss", %{"id" => id}, socket) do
        dismissed = [id | socket.assigns.dismissed]
        {:noreply, socket |> assign(dismissed: dismissed) |> LanternUI.store("news:\#{socket.assigns.user.id}", dismissed)}
      end

  People can change what their browser keeps, so check the value like any other input. On a shared
  computer the next person has the same browser: put the user in the `key`, and no secret in the
  value.
  """
  attr(:key, :string, required: true, doc: "Name of the value in this browser.")

  attr(:on_load, :string,
    required: true,
    doc: "Event for the value that was kept, with `key` and `value`."
  )

  attr(:rest, :global, doc: "HTML attributes, and `phx-target` for a LiveComponent.")

  def browser_storage(assigns) do
    ~H"""
    <span
      id={"lui-store-#{@key}"}
      hidden
      phx-hook="LanternBrowserStorage"
      data-key={@key}
      data-on-load={@on_load}
      {@rest}
    ></span>
    """
  end
end
